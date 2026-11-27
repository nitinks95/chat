import 'dart:async';
import 'dart:math';

import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/chat_socket_client.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:chat_mobile/features/groups/group_crypto_service.dart';
import 'package:fixnum/fixnum.dart';

/// Repository coordinating group lifecycle, SQLite persistence ([GroupDao],
/// [MessageDao]), Signal Sender Key distribution/rotation ([GroupCryptoService]),
/// and Phoenix WebSocket transport ([ChatSocketClient]).
class GroupRepository {
  GroupRepository({
    required AppDatabase db,
    required SignalEngine crypto,
    required ChatSocketClient socket,
    GroupCryptoService? cryptoService,
    String? deviceId,
    bool autoStart = true,
  })  : _db = db,
        _crypto = crypto,
        _socket = socket,
        _deviceId = deviceId ?? socket.deviceId {
    this.cryptoService = cryptoService ??
        GroupCryptoService.fromDatabase(
          db: db,
          crypto: crypto,
          onSendSkdm: _dispatchSkdmEnvelope,
        );
    if (autoStart) {
      start();
    }
  }

  final AppDatabase _db;
  final SignalEngine _crypto;
  final ChatSocketClient _socket;
  final String _deviceId;
  late final GroupCryptoService cryptoService;

  final Random _random = Random.secure();
  final Map<String, Future<void>> _groupSendLocks = <String, Future<void>>{};

  StreamSubscription<InboundMessage>? _inboundMsgSub;
  StreamSubscription<InboundGroupEvent>? _groupEventSub;
  StreamSubscription<SocketConnectionState>? _connectionSub;
  Future<void> _inboundQueue = Future<void>.value();
  bool _started = false;
  bool _disposed = false;

  final Map<String, Envelope> _preparedGroupEnvelopes = <String, Envelope>{};
  static const int _maxProcessedSkdms = 1000;
  final List<String> _processedSkdmOrder = <String>[];
  final Set<String> _processedSkdmIds = <String>{};

  void _recordProcessedSkdm(String id) {
    if (_processedSkdmIds.add(id)) {
      _processedSkdmOrder.add(id);
      if (_processedSkdmOrder.length > _maxProcessedSkdms) {
        final oldest = _processedSkdmOrder.removeAt(0);
        _processedSkdmIds.remove(oldest);
      }
    }
  }

  /// Starts listening for inbound group messages, SKDMs, `group:event` pushes,
  /// and socket reconnections.
  void start() {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    _inboundMsgSub = _socket.inboundMessages.listen(_enqueueInboundMessage);
    _groupEventSub = _socket.groupEvents.listen(_enqueueGroupEvent);
    _connectionSub = _socket.connectionState.listen((state) {
      if (state == SocketConnectionState.connected && !_disposed) {
        unawaited(flushPendingMessages());
      }
    });
  }

  /// Creates or updates local group metadata in [GroupDao].
  Future<void> createGroup(
    String groupId,
    List<String> memberIds, {
    String? name,
    int epoch = 1,
    List<String>? adminIds,
  }) {
    return cryptoService.createGroup(
      groupId,
      memberIds,
      name: name,
      epoch: epoch,
      adminIds: adminIds,
    );
  }

  /// Persists a group message locally as [MessageStatus.pending] first, then
  /// encrypts (with lazy SKDM rotation if needed) and transmits over [ChatSocketClient].
  Future<String> sendGroupMessage(String groupId, String text) async {
    if (groupId.trim().isEmpty) {
      throw ArgumentError.value(groupId, 'groupId', 'Cannot be empty');
    }

    final messageId = _generateUuidV4();
    final now = DateTime.now().toUtc();
    await _db.messageDao.insertMessage(
      MessageEntry(
        id: messageId,
        chatId: groupId,
        senderId: _crypto.userId,
        content: text,
        status: MessageStatus.pending,
        timestamp: now,
        isGroup: true,
      ),
    );

    if (_socket.isConnected) {
      await _sendPendingEntry(groupId, messageId, text, now);
    }

    return messageId;
  }

  /// Sends all persisted pending group messages when the socket is connected.
  Future<void> flushPendingMessages() async {
    if (_disposed || !_socket.isConnected) {
      return;
    }
    final pendingGroupMsgs = (await _db.outboxDao.getPendingMessages())
        .where((msg) => msg.isGroup);

    for (final msg in pendingGroupMsgs) {
      if (_disposed || !_socket.isConnected) {
        break;
      }
      await _sendPendingEntry(msg.chatId, msg.id, msg.content, msg.timestamp);
    }
  }

  /// Marks [groupId]'s Sender Key stale and removes [memberId] from local state.
  Future<void> onMemberEvicted(
    String groupId,
    String memberId, {
    int? epoch,
  }) {
    return cryptoService.onMemberEvicted(groupId, memberId, epoch: epoch);
  }

  /// Returns true if [groupId]'s outbound Sender Key needs rotation before sending.
  Future<bool> isSenderKeyStale(String groupId) {
    return cryptoService.isSenderKeyStale(groupId);
  }

  /// Marks [messageId] as read locally and emits a `READ` receipt to [senderId].
  Future<void> sendReadReceipt(String messageId, String senderId) async {
    if (messageId.trim().isEmpty) {
      throw ArgumentError.value(messageId, 'messageId', 'Cannot be empty');
    }
    await _db.messageDao.updateStatus(messageId, MessageStatus.read);
    if (_socket.isConnected) {
      try {
        await _socket.sendReceipt(
          messageId: messageId,
          recipientId: senderId,
          type: ReceiptType.READ,
          recipientDeviceId: _deviceId,
        );
      } on ChatSocketException {
        // Best-effort emit.
      }
    }
  }

  Stream<List<MessageEntry>> watchMessages(String groupId) {
    return _db.messageDao.watchMessagesForChat(groupId);
  }

  Stream<List<GroupEntry>> watchGroups() {
    return _db.groupDao.watchGroups();
  }

  Future<GroupEntry?> getGroup(String groupId) {
    return _db.groupDao.getGroupById(groupId);
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _inboundMsgSub?.cancel();
    await _groupEventSub?.cancel();
    await _connectionSub?.cancel();
    _inboundMsgSub = null;
    _groupEventSub = null;
    _connectionSub = null;
  }

  Future<void> _sendPendingEntry(
    String groupId,
    String messageId,
    String text,
    DateTime timestamp,
  ) {
    return _withGroupSendLock(groupId, () async {
      if (_disposed || !_socket.isConnected) {
        return;
      }
      final fresh = await _db.messageDao.findMessageById(messageId);
      if (fresh == null || fresh.status != MessageStatus.pending) {
        return;
      }

      try {
        var envelope = _preparedGroupEnvelopes[messageId];
        if (envelope == null) {
          final groupMessage = await cryptoService.sendGroupMessage(groupId, text);
          final tsMs = timestamp.toUtc().millisecondsSinceEpoch;
          envelope = Envelope(
            messageId: messageId,
            sourceDeviceId: _crypto.userId,
            destinationId: groupId,
            timestampMs: Int64(tsMs),
            encryptedGroup: groupMessage,
          );
          _preparedGroupEnvelopes[messageId] = envelope;
        }

        await _dispatchGroupEnvelope(envelope);
        _preparedGroupEnvelopes.remove(messageId);
        await _db.outboxDao.markSent(messageId);
      } on SignalCryptoException {
        _preparedGroupEnvelopes.remove(messageId);
        await _db.outboxDao.markFailed(messageId);
      } on ChatSocketException catch (err) {
        if (err.isTerminal) {
          _preparedGroupEnvelopes.remove(messageId);
          await _db.outboxDao.markFailed(messageId);
        }
      }
    });
  }

  Future<void> _dispatchSkdmEnvelope(
    String recipientId,
    Encrypted1to1Message encryptedSkdm,
  ) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final envelope = Envelope(
      messageId: 'skdm:${_generateUuidV4()}',
      sourceDeviceId: _crypto.userId,
      destinationId: recipientId,
      timestampMs: Int64(nowMs),
      encrypted1to1: encryptedSkdm,
    );
    final ack = await _socket.sendEnvelope(envelope);
    if (ack.status.toUpperCase() != 'ACCEPTED') {
      throw ChatSocketException(
        'Unexpected SKDM ACK status: ${ack.status}',
        isTerminal: true,
      );
    }
  }

  Future<void> _dispatchGroupEnvelope(Envelope envelope) async {
    final ack = await _socket.sendEnvelope(envelope);
    if (ack.status.toUpperCase() != 'ACCEPTED') {
      throw ChatSocketException(
        'Unexpected group message ACK status: ${ack.status}',
        isTerminal: true,
      );
    }
  }

  void _enqueueInboundMessage(InboundMessage inbound) {
    _inboundQueue = _inboundQueue
        .then((_) => _handleInboundMessage(inbound))
        .catchError((_) {});
  }

  void _enqueueGroupEvent(InboundGroupEvent event) {
    _inboundQueue = _inboundQueue
        .then((_) => _handleGroupEvent(event))
        .catchError((_) {});
  }

  Future<void> _handleInboundMessage(InboundMessage inbound) async {
    if (_disposed) {
      return;
    }

    final env = inbound.envelope;
    if (env == null) {
      return;
    }

    final messageId =
        inbound.messageId.isNotEmpty ? inbound.messageId : env.messageId;
    final senderId =
        inbound.senderId.isNotEmpty ? inbound.senderId : env.sourceDeviceId;
    if (messageId.isEmpty || senderId.isEmpty) {
      return;
    }

    // Never process self-echoed group messages or SKDMs against local state.
    if (senderId == _crypto.userId) {
      return;
    }

    if (env.hasEncrypted1to1() && messageId.startsWith('skdm:')) {
      if (_processedSkdmIds.contains(messageId)) {
        await _emitDeliveredReceipt(messageId, senderId);
        return;
      }
      try {
        await cryptoService.decryptAndProcessSenderKeyDistribution(
          senderId,
          env.encrypted1to1,
        );
        _recordProcessedSkdm(messageId);
        await _emitDeliveredReceipt(messageId, senderId);
      } on Object {
        // Invalid or already consumed SKDM: record and emit DELIVERED receipt so message is not stuck in queue.
        _recordProcessedSkdm(messageId);
        await _emitDeliveredReceipt(messageId, senderId);
      }
      return;
    }

    if (!env.hasEncryptedGroup()) {
      return;
    }

    final groupMsg = env.encryptedGroup;
    final groupId = groupMsg.groupId.isNotEmpty
        ? groupMsg.groupId
        : env.destinationId;
    if (groupId.isEmpty) {
      return;
    }

    // Duplicate suppression before advancing Sender Key chain state.
    final existing = await _db.messageDao.findMessageById(messageId);
    if (existing != null) {
      await _emitDeliveredReceipt(messageId, senderId);
      return;
    }

    final String plaintext;
    try {
      plaintext = await cryptoService.processGroupMessage(
        groupId,
        senderId,
        groupMsg,
      );
    } on DecryptionException {
      return;
    }

    final timestamp = env.hasTimestampMs() && env.timestampMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(
            env.timestampMs.toInt(),
            isUtc: true,
          )
        : DateTime.now().toUtc();

    await _db.messageDao.insertMessage(
      MessageEntry(
        id: messageId,
        chatId: groupId,
        senderId: senderId,
        content: plaintext,
        status: MessageStatus.delivered,
        timestamp: timestamp,
        isGroup: true,
      ),
    );

    await _emitDeliveredReceipt(messageId, senderId);
  }

  Future<void> _handleGroupEvent(InboundGroupEvent event) async {
    if (_disposed) {
      return;
    }
    if (event.type == 'member_removed' &&
        event.groupId.isNotEmpty &&
        event.removedUserId.isNotEmpty) {
      await cryptoService.onMemberEvicted(
        event.groupId,
        event.removedUserId,
        epoch: event.epoch > 0 ? event.epoch : null,
      );
    }
  }

  Future<void> _emitDeliveredReceipt(String messageId, String senderId) async {
    if (!_socket.isConnected) {
      return;
    }
    try {
      await _socket.sendReceipt(
        messageId: messageId,
        recipientId: senderId,
        type: ReceiptType.DELIVERED,
        recipientDeviceId: _deviceId,
      );
    } on ChatSocketException {
      // Best-effort ACK.
    }
  }

  String _generateUuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  Future<T> _withGroupSendLock<T>(
    String groupId,
    Future<T> Function() action,
  ) {
    final prev = _groupSendLocks[groupId] ?? Future<void>.value();
    final completer = Completer<void>();
    final next = prev.whenComplete(() {}).then((_) => completer.future);
    _groupSendLocks[groupId] = next;

    return prev.whenComplete(() {}).then((_) async {
      try {
        return await action();
      } finally {
        completer.complete();
        if (identical(_groupSendLocks[groupId], next)) {
          _groupSendLocks.remove(groupId);
        }
      }
    });
  }
}
