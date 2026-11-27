import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/chat_socket_client.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:chat_mobile/core/sync/outbox_worker.dart';

/// Repository coordinating local SQLite message persistence, Signal 1:1 E2EE,
/// offline outbox flushing, and inbound message/receipt handling.
class ChatRepository {
  ChatRepository({
    required AppDatabase db,
    required SignalEngine crypto,
    required ChatSocketClient socket,
    String? deviceId,
    OutboxWorker? outboxWorker,
    bool autoStart = true,
  })  : _db = db,
        _crypto = crypto,
        _socket = socket,
        _deviceId = deviceId ?? socket.deviceId,
        outboxWorker = outboxWorker ??
            OutboxWorker(
              db: db,
              crypto: crypto,
              socket: socket,
              sourceUserId: crypto.userId,
            ) {
    if (autoStart) {
      start();
    }
  }

  final AppDatabase _db;
  final SignalEngine _crypto;
  final ChatSocketClient _socket;
  final String _deviceId;
  final OutboxWorker outboxWorker;

  final Random _random = Random.secure();
  StreamSubscription<InboundMessage>? _inboundMsgSub;
  StreamSubscription<InboundReceipt>? _inboundReceiptSub;
  Future<void> _inboundQueue = Future<void>.value();
  bool _started = false;
  bool _disposed = false;

  /// Starts listening for inbound messages/receipts and enables outbox sync.
  void start() {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    outboxWorker.startSync();
    _inboundMsgSub = _socket.inboundMessages.listen(_enqueueInboundMessage);
    _inboundReceiptSub = _socket.inboundReceipts.listen(_enqueueInboundReceipt);
  }

  /// Persists a 1:1 message locally as [MessageStatus.pending] first for offline
  /// durability, then triggers an asynchronous outbox flush.
  Future<String> sendMessage(String recipientId, String text) async {
    if (recipientId.trim().isEmpty) {
      throw ArgumentError.value(recipientId, 'recipientId', 'Cannot be empty');
    }

    final messageId = _generateUuidV4();
    await _db.messageDao.insertMessage(
      MessageEntry(
        id: messageId,
        chatId: recipientId,
        senderId: _crypto.userId,
        content: text,
        status: MessageStatus.pending,
        timestamp: DateTime.now().toUtc(),
        isGroup: false,
      ),
    );

    if (_socket.isConnected) {
      unawaited(outboxWorker.flush());
    }

    return messageId;
  }

  /// Marks [messageId] as [MessageStatus.read] in SQLite and emits a `READ`
  /// receipt over the socket to [senderId].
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
        // Best-effort emit; local read state is already persisted.
      }
    }
  }

  /// Watches persisted messages for [chatId] ordered chronologically.
  Stream<List<MessageEntry>> watchMessages(String chatId) {
    return _db.messageDao.watchMessagesForChat(chatId);
  }

  /// Releases socket listeners and stops the [OutboxWorker].
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _inboundMsgSub?.cancel();
    await _inboundReceiptSub?.cancel();
    _inboundMsgSub = null;
    _inboundReceiptSub = null;
    await outboxWorker.dispose();
  }

  void _enqueueInboundMessage(InboundMessage inbound) {
    _inboundQueue = _inboundQueue
        .then((_) => _handleInboundMessage(inbound))
        .catchError((_) {});
  }

  void _enqueueInboundReceipt(InboundReceipt receipt) {
    _inboundQueue = _inboundQueue
        .then((_) => _handleInboundReceipt(receipt))
        .catchError((_) {});
  }

  Future<void> _handleInboundMessage(InboundMessage inbound) async {
    if (_disposed) {
      return;
    }

    final env = inbound.envelope;
    if (env == null || !env.hasEncrypted1to1()) {
      return;
    }

    final messageId =
        inbound.messageId.isNotEmpty ? inbound.messageId : env.messageId;
    final senderId =
        inbound.senderId.isNotEmpty ? inbound.senderId : env.sourceDeviceId;
    if (messageId.isEmpty || senderId.isEmpty) {
      return;
    }

    // Sender Key Distribution Messages travel inside 1:1 E2EE envelopes with
    // `skdm:` message IDs and are handled by GroupRepository.
    if (messageId.startsWith('skdm:')) {
      return;
    }

    // Duplicate suppression: never re-run Double Ratchet on already-persisted IDs.
    final existing = await _db.messageDao.findMessageById(messageId);
    if (existing != null) {
      await _emitDeliveredReceipt(messageId, senderId);
      return;
    }

    final Uint8List plaintextBytes;
    try {
      plaintextBytes = await _crypto.decrypt1to1(senderId, env.encrypted1to1);
    } on SignalCryptoException {
      return;
    }

    final String text;
    try {
      text = utf8.decode(plaintextBytes);
    } on FormatException {
      // Decode error: store placeholder and emit DELIVERED receipt so message is not stuck in queue.
      final timestamp = env.hasTimestampMs() && env.timestampMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(
              env.timestampMs.toInt(),
              isUtc: true,
            )
          : DateTime.now().toUtc();
      await _db.messageDao.insertMessage(
        MessageEntry(
          id: messageId,
          chatId: senderId,
          senderId: senderId,
          content: '[Malformed UTF-8 message]',
          status: MessageStatus.delivered,
          timestamp: timestamp,
          isGroup: false,
        ),
      );
      await _emitDeliveredReceipt(messageId, senderId);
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
        chatId: senderId,
        senderId: senderId,
        content: text,
        status: MessageStatus.delivered,
        timestamp: timestamp,
        isGroup: false,
      ),
    );

    await _emitDeliveredReceipt(messageId, senderId);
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
      // Best-effort ACK; server retains un-acked offline items until acknowledged.
    }
  }

  Future<void> _handleInboundReceipt(InboundReceipt receipt) async {
    if (_disposed || receipt.messageId.isEmpty) {
      return;
    }

    final msg = await _db.messageDao.findMessageById(receipt.messageId);
    if (msg == null) {
      return;
    }
    if (!msg.isGroup && receipt.fromUserId != msg.chatId) {
      return;
    }

    final MessageStatus? targetStatus = switch (receipt.type) {
      ReceiptType.SENT => MessageStatus.sent,
      ReceiptType.DELIVERED => MessageStatus.delivered,
      ReceiptType.READ => MessageStatus.read,
      _ => null,
    };

    if (targetStatus != null) {
      await _db.messageDao.updateStatus(receipt.messageId, targetStatus);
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
}
