import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:fixnum/fixnum.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Connection lifecycle state exposed by [ChatSocketClient].
enum SocketConnectionState {
  disconnected,
  connecting,
  connected,
}

/// Decoded inbound message event pushed on `message:inbound`.
class InboundMessage {
  const InboundMessage({
    required this.messageId,
    required this.senderId,
    this.envelope,
    this.rawPayload,
  });

  final String messageId;
  final String senderId;
  final Envelope? envelope;
  final Uint8List? rawPayload;
}

/// Decoded inbound receipt event pushed on `receipt:inbound`.
class InboundReceipt {
  const InboundReceipt({
    required this.messageId,
    required this.fromUserId,
    required this.type,
  });

  final String messageId;
  final String fromUserId;
  final ReceiptType type;
}

/// Decoded group lifecycle event pushed on `group:event`.
class InboundGroupEvent {
  const InboundGroupEvent({
    required this.type,
    required this.groupId,
    required this.epoch,
    required this.removedUserId,
    required this.actorUserId,
  });

  final String type;
  final String groupId;
  final int epoch;
  final String removedUserId;
  final String actorUserId;
}

/// Server acknowledgement returned for `message:send` and `receipt:ack` pushes.
class SendAck {
  const SendAck({
    required this.messageId,
    required this.status,
  });

  final String messageId;
  final String status;
}

/// Error raised by [ChatSocketClient] for transport failures or server rejections.
class ChatSocketException implements Exception {
  ChatSocketException(this.message, {this.isTerminal = false});

  final String message;
  final bool isTerminal;

  @override
  String toString() => 'ChatSocketException($message, terminal: $isTerminal)';
}

/// Decoded Phoenix V2 binary client push frame.
class DecodedClientBinaryPush {
  const DecodedClientBinaryPush({
    required this.joinRef,
    required this.ref,
    required this.topic,
    required this.event,
    required this.payload,
  });

  final String joinRef;
  final String ref;
  final String topic;
  final String event;
  final Uint8List payload;
}

/// Decoded Phoenix V2 binary server frame (push or broadcast).
class DecodedServerBinaryFrame {
  const DecodedServerBinaryFrame({
    required this.kind,
    required this.topic,
    required this.event,
    required this.payload,
    this.joinRef,
    this.ref,
    this.status,
  });

  final int kind;
  final String topic;
  final String event;
  final Uint8List payload;
  final String? joinRef;
  final String? ref;
  final String? status;
}

/// Encoder and decoder for Phoenix Channels v2 (`vsn=2.0.0`) binary frames.
class PhoenixWireCodec {
  static const int kindPush = 0;
  static const int kindReply = 1;
  static const int kindBroadcast = 2;

  /// Encodes a client -> server binary push frame matching `Phoenix.Socket.V2.JSONSerializer.decode_binary/1`.
  static Uint8List encodeClientBinaryPush({
    required String joinRef,
    required String ref,
    required String topic,
    required String event,
    required Uint8List payload,
  }) {
    final joinRefBytes = utf8.encode(joinRef);
    final refBytes = utf8.encode(ref);
    final topicBytes = utf8.encode(topic);
    final eventBytes = utf8.encode(event);

    _checkSize(joinRefBytes.length, 'joinRef');
    _checkSize(refBytes.length, 'ref');
    _checkSize(topicBytes.length, 'topic');
    _checkSize(eventBytes.length, 'event');

    final builder = BytesBuilder(copy: false)
      ..addByte(kindPush)
      ..addByte(joinRefBytes.length)
      ..addByte(refBytes.length)
      ..addByte(topicBytes.length)
      ..addByte(eventBytes.length)
      ..add(joinRefBytes)
      ..add(refBytes)
      ..add(topicBytes)
      ..add(eventBytes)
      ..add(payload);
    return builder.toBytes();
  }

  /// Decodes a client -> server binary push frame (primarily for loopback test servers).
  static DecodedClientBinaryPush decodeClientBinaryPush(Uint8List bytes) {
    if (bytes.length < 5 || bytes[0] != kindPush) {
      throw FormatException('Invalid client binary push frame');
    }
    final joinRefSize = bytes[1];
    final refSize = bytes[2];
    final topicSize = bytes[3];
    final eventSize = bytes[4];
    var offset = 5;
    final headerEnd = offset + joinRefSize + refSize + topicSize + eventSize;
    if (bytes.length < headerEnd) {
      throw FormatException('Truncated client binary push frame');
    }

    final joinRef =
        utf8.decode(bytes.sublist(offset, offset + joinRefSize));
    offset += joinRefSize;
    final ref = utf8.decode(bytes.sublist(offset, offset + refSize));
    offset += refSize;
    final topic = utf8.decode(bytes.sublist(offset, offset + topicSize));
    offset += topicSize;
    final event = utf8.decode(bytes.sublist(offset, offset + eventSize));
    offset += eventSize;

    return DecodedClientBinaryPush(
      joinRef: joinRef,
      ref: ref,
      topic: topic,
      event: event,
      payload: Uint8List.fromList(bytes.sublist(offset)),
    );
  }

  /// Encodes a server -> client binary push frame matching `Phoenix.Socket.V2.JSONSerializer.encode!(%Message{})`.
  static Uint8List encodeServerBinaryPush({
    required String joinRef,
    required String topic,
    required String event,
    required Uint8List payload,
  }) {
    final joinRefBytes = utf8.encode(joinRef);
    final topicBytes = utf8.encode(topic);
    final eventBytes = utf8.encode(event);

    _checkSize(joinRefBytes.length, 'joinRef');
    _checkSize(topicBytes.length, 'topic');
    _checkSize(eventBytes.length, 'event');

    final builder = BytesBuilder(copy: false)
      ..addByte(kindPush)
      ..addByte(joinRefBytes.length)
      ..addByte(topicBytes.length)
      ..addByte(eventBytes.length)
      ..add(joinRefBytes)
      ..add(topicBytes)
      ..add(eventBytes)
      ..add(payload);
    return builder.toBytes();
  }

  /// Decodes a server -> client binary frame (`push`, `reply`, or `broadcast`).
  static DecodedServerBinaryFrame decodeServerBinaryFrame(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw FormatException('Empty Phoenix binary frame');
    }
    final kind = bytes[0];
    if (kind == kindPush) {
      if (bytes.length < 4) {
        throw FormatException('Truncated Phoenix binary push');
      }
      final joinRefSize = bytes[1];
      final topicSize = bytes[2];
      final eventSize = bytes[3];
      var offset = 4;
      final headerEnd = offset + joinRefSize + topicSize + eventSize;
      if (bytes.length < headerEnd) {
        throw FormatException('Truncated Phoenix binary push payload');
      }
      final joinRef = utf8.decode(bytes.sublist(offset, offset + joinRefSize));
      offset += joinRefSize;
      final topic = utf8.decode(bytes.sublist(offset, offset + topicSize));
      offset += topicSize;
      final event = utf8.decode(bytes.sublist(offset, offset + eventSize));
      offset += eventSize;
      return DecodedServerBinaryFrame(
        kind: kind,
        joinRef: joinRef,
        topic: topic,
        event: event,
        payload: Uint8List.fromList(bytes.sublist(offset)),
      );
    }

    if (kind == kindBroadcast) {
      if (bytes.length < 3) {
        throw FormatException('Truncated Phoenix binary broadcast');
      }
      final topicSize = bytes[1];
      final eventSize = bytes[2];
      var offset = 3;
      final headerEnd = offset + topicSize + eventSize;
      if (bytes.length < headerEnd) {
        throw FormatException('Truncated Phoenix binary broadcast payload');
      }
      final topic = utf8.decode(bytes.sublist(offset, offset + topicSize));
      offset += topicSize;
      final event = utf8.decode(bytes.sublist(offset, offset + eventSize));
      offset += eventSize;
      return DecodedServerBinaryFrame(
        kind: kind,
        topic: topic,
        event: event,
        payload: Uint8List.fromList(bytes.sublist(offset)),
      );
    }

    if (kind == kindReply) {
      if (bytes.length < 5) {
        throw FormatException('Truncated Phoenix binary reply');
      }
      final joinRefSize = bytes[1];
      final refSize = bytes[2];
      final topicSize = bytes[3];
      final statusSize = bytes[4];
      var offset = 5;
      final headerEnd =
          offset + joinRefSize + refSize + topicSize + statusSize;
      if (bytes.length < headerEnd) {
        throw FormatException('Truncated Phoenix binary reply payload');
      }
      final joinRef = utf8.decode(bytes.sublist(offset, offset + joinRefSize));
      offset += joinRefSize;
      final ref = utf8.decode(bytes.sublist(offset, offset + refSize));
      offset += refSize;
      final topic = utf8.decode(bytes.sublist(offset, offset + topicSize));
      offset += topicSize;
      final status = utf8.decode(bytes.sublist(offset, offset + statusSize));
      offset += statusSize;
      return DecodedServerBinaryFrame(
        kind: kind,
        joinRef: joinRef,
        ref: ref,
        topic: topic,
        event: 'phx_reply',
        status: status,
        payload: Uint8List.fromList(bytes.sublist(offset)),
      );
    }

    throw FormatException('Unknown Phoenix binary frame kind: $kind');
  }

  static void _checkSize(int length, String field) {
    if (length > 255) {
      throw ArgumentError.value(
        length,
        field,
        'Phoenix V2 header field cannot exceed 255 bytes',
      );
    }
  }
}

/// Persistent Phoenix Channels WebSocket client connecting to `/socket`.
class ChatSocketClient {
  ChatSocketClient({
    required this.userId,
    this.deviceId = 'default',
    Uri? baseUri,
    String? token,
    Duration heartbeatInterval = const Duration(seconds: 30),
    Duration requestTimeout = const Duration(seconds: 10),
    Duration initialReconnectDelay = const Duration(milliseconds: 500),
    Duration maxReconnectDelay = const Duration(seconds: 30),
    WebSocketChannel Function(Uri uri)? channelFactory,
  })  : _baseUri =
            baseUri ?? Uri.parse('ws://localhost:3100/socket/websocket'),
        _token = token,
        _heartbeatInterval = heartbeatInterval,
        _requestTimeout = requestTimeout,
        _initialReconnectDelay = initialReconnectDelay,
        _maxReconnectDelay = maxReconnectDelay,
        _channelFactory = channelFactory ?? WebSocketChannel.connect;

  final String userId;
  final String deviceId;
  final Uri _baseUri;
  final String? _token;
  final Duration _heartbeatInterval;
  final Duration _requestTimeout;
  final Duration _initialReconnectDelay;
  final Duration _maxReconnectDelay;
  final WebSocketChannel Function(Uri uri) _channelFactory;

  final StreamController<SocketConnectionState> _stateController =
      StreamController<SocketConnectionState>.broadcast();
  final StreamController<InboundMessage> _inboundMessageController =
      StreamController<InboundMessage>.broadcast();
  final StreamController<InboundReceipt> _inboundReceiptController =
      StreamController<InboundReceipt>.broadcast();
  final StreamController<InboundGroupEvent> _inboundGroupEventController =
      StreamController<InboundGroupEvent>.broadcast();

  final Map<String, Completer<Map<String, dynamic>>> _pendingReplies =
      <String, Completer<Map<String, dynamic>>>{};

  SocketConnectionState _state = SocketConnectionState.disconnected;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _channelSub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  Future<void>? _connectingFuture;

  int _refCounter = 0;
  String _joinRef = '1';
  int _reconnectAttempts = 0;
  bool _manualDisconnect = false;
  bool _disposed = false;

  String get _topic => 'chat:$userId';

  bool get isConnected => _state == SocketConnectionState.connected;

  SocketConnectionState get currentState => _state;

  Stream<SocketConnectionState> get connectionState => _stateController.stream;

  Stream<InboundMessage> get inboundMessages =>
      _inboundMessageController.stream;

  Stream<InboundReceipt> get inboundReceipts =>
      _inboundReceiptController.stream;

  Stream<InboundGroupEvent> get groupEvents =>
      _inboundGroupEventController.stream;

  /// Connects to the Phoenix WebSocket gateway and joins `chat:<userId>`.
  Future<void> connect() async {
    if (_disposed) {
      throw StateError('ChatSocketClient has been disposed');
    }
    if (_state == SocketConnectionState.connected) {
      return;
    }
    if (_connectingFuture != null) {
      return _connectingFuture;
    }

    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    final future = _openAndJoin();
    _connectingFuture = future;
    try {
      await future;
    } finally {
      if (identical(_connectingFuture, future)) {
        _connectingFuture = null;
      }
    }
  }

  /// Disconnects cleanly and stops automatic reconnection.
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _teardownChannel();
    _setState(SocketConnectionState.disconnected);
  }

  /// Sends a serialized Protobuf [Envelope] as a Phoenix V2 binary frame on `message:send`.
  Future<SendAck> sendEnvelope(Envelope envelope) async {
    if (!isConnected || _channel == null) {
      throw ChatSocketException('Socket is disconnected', isTerminal: false);
    }

    final ref = _nextRef();
    final bytes = PhoenixWireCodec.encodeClientBinaryPush(
      joinRef: _joinRef,
      ref: ref,
      topic: _topic,
      event: 'message:send',
      payload: Uint8List.fromList(envelope.writeToBuffer()),
    );

    final reply = await _sendAndAwaitReply(ref, () => _channel!.sink.add(bytes));
    final status = (reply['status'] as String?) ?? 'ACCEPTED';
    final id = (reply['id'] as String?) ?? envelope.messageId;
    return SendAck(messageId: id, status: status);
  }

  /// Sends a JSON map `message:send` frame with base64 payload.
  Future<SendAck> sendRawMessage({
    required String messageId,
    required String to,
    required Uint8List payload,
  }) async {
    if (!isConnected || _channel == null) {
      throw ChatSocketException('Socket is disconnected', isTerminal: false);
    }

    final ref = _nextRef();
    final frame = jsonEncode(<dynamic>[
      _joinRef,
      ref,
      _topic,
      'message:send',
      <String, dynamic>{
        'id': messageId,
        'to': to,
        'payload_b64': base64Encode(payload),
      },
    ]);

    final reply = await _sendAndAwaitReply(ref, () => _channel!.sink.add(frame));
    final status = (reply['status'] as String?) ?? 'ACCEPTED';
    final id = (reply['id'] as String?) ?? messageId;
    return SendAck(messageId: id, status: status);
  }

  /// Sends a binary Protobuf `ReceiptMessage` inside an [Envelope] on `receipt:ack`.
  Future<SendAck> sendReceipt({
    required String messageId,
    required String recipientId,
    required ReceiptType type,
    String? recipientDeviceId,
  }) async {
    if (!isConnected || _channel == null) {
      throw ChatSocketException('Socket is disconnected', isTerminal: false);
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final envelope = Envelope(
      messageId: '$messageId:${type.name}',
      sourceDeviceId: userId,
      destinationId: recipientId,
      timestampMs: Int64(nowMs),
      receipt: ReceiptMessage(
        messageId: messageId,
        recipientDeviceId: recipientDeviceId ?? deviceId,
        eventType: type,
        timestampMs: Int64(nowMs),
      ),
    );

    final ref = _nextRef();
    final bytes = PhoenixWireCodec.encodeClientBinaryPush(
      joinRef: _joinRef,
      ref: ref,
      topic: _topic,
      event: 'receipt:ack',
      payload: Uint8List.fromList(envelope.writeToBuffer()),
    );

    final reply = await _sendAndAwaitReply(ref, () => _channel!.sink.add(bytes));
    final status = (reply['status'] as String?) ?? 'ACKED';
    final id = (reply['id'] as String?) ?? messageId;
    return SendAck(messageId: id, status: status);
  }

  /// Releases all streams, timers, and underlying WebSocket resources.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await disconnect();
    await _stateController.close();
    await _inboundMessageController.close();
    await _inboundReceiptController.close();
    await _inboundGroupEventController.close();
  }

  Future<void> _openAndJoin() async {
    _setState(SocketConnectionState.connecting);

    final token = _token;
    final query = <String, String>{
      ..._baseUri.queryParameters,
      'vsn': '2.0.0',
      'device_id': deviceId,
      if (token != null && token.isNotEmpty) 'token': token else 'user_id': userId,
    };
    final wsUri = _normalizeSocketUri(_baseUri).replace(queryParameters: query);

    WebSocketChannel? channel;
    try {
      channel = _channelFactory(wsUri);
      await channel.ready;
      if (_disposed || _manualDisconnect) {
        try {
          await channel.sink.close();
        } catch (_) {}
        _setState(SocketConnectionState.disconnected);
        return;
      }
      _channel = channel;
      _channelSub = channel.stream.listen(
        _handleIncomingFrame,
        onError: _handleSocketError,
        onDone: _handleSocketDone,
        cancelOnError: false,
      );

      _joinRef = _nextRef();
      final joinFrame = jsonEncode(<dynamic>[
        _joinRef,
        _joinRef,
        _topic,
        'phx_join',
        <String, dynamic>{},
      ]);
      await _sendAndAwaitReply(_joinRef, () => channel!.sink.add(joinFrame));

      if (_disposed || _manualDisconnect) {
        await _teardownChannel();
        _setState(SocketConnectionState.disconnected);
        return;
      }

      _reconnectAttempts = 0;
      _startHeartbeat();
      _setState(SocketConnectionState.connected);
    } catch (err) {
      await _teardownChannel();
      _setState(SocketConnectionState.disconnected);
      if (err is ChatSocketException) {
        rethrow;
      }
      throw ChatSocketException('Failed to connect: $err', isTerminal: false);
    }
  }

  static Uri _normalizeSocketUri(Uri uri) {
    if (uri.path.endsWith('/websocket')) {
      return uri;
    }
    final normalizedPath = uri.path.endsWith('/')
        ? '${uri.path}websocket'
        : '${uri.path}/websocket';
    return uri.replace(path: normalizedPath);
  }

  Future<Map<String, dynamic>> _sendAndAwaitReply(
    String ref,
    void Function() sendAction,
  ) async {
    final completer = Completer<Map<String, dynamic>>();
    _pendingReplies[ref] = completer;

    try {
      sendAction();
    } catch (err) {
      _pendingReplies.remove(ref);
      throw ChatSocketException('Socket write failed: $err', isTerminal: false);
    }

    try {
      return await completer.future.timeout(_requestTimeout, onTimeout: () {
        _pendingReplies.remove(ref);
        throw ChatSocketException(
          'Timed out waiting for server reply (ref=$ref)',
          isTerminal: false,
        );
      });
    } catch (err) {
      _pendingReplies.remove(ref);
      rethrow;
    }
  }

  void _handleIncomingFrame(dynamic frame) {
    if (_disposed) {
      return;
    }
    try {
      if (frame is String) {
        _handleTextFrame(frame);
      } else if (frame is List<int>) {
        _handleBinaryFrame(Uint8List.fromList(frame));
      }
    } catch (_) {
      // Malformed frames are ignored rather than crashing the socket stream.
    }
  }

  void _handleTextFrame(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.length < 5) {
      return;
    }
    final ref = decoded[1]?.toString();
    final event = decoded[3]?.toString() ?? '';
    final payload = decoded[4];

    if (event == 'phx_reply' && ref != null) {
      final completer = _pendingReplies.remove(ref);
      if (completer != null && !completer.isCompleted) {
        if (payload is Map) {
          final status = payload['status']?.toString();
          final response = payload['response'];
          final responseMap = response is Map
              ? Map<String, dynamic>.from(response)
              : <String, dynamic>{};
          if (status == 'ok') {
            completer.complete(responseMap);
          } else {
            final reason = responseMap['reason']?.toString() ?? 'server_error';
            completer.completeError(
              ChatSocketException(
                reason,
                isTerminal: _isTerminalReason(reason),
              ),
            );
          }
        } else {
          completer.complete(<String, dynamic>{});
        }
      }
      return;
    }

    if (event == 'receipt:inbound' && payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      final msgId = map['id']?.toString() ?? '';
      final from = map['from']?.toString() ?? '';
      final type = _parseReceiptType(map['type']?.toString());
      if (msgId.isNotEmpty && type != ReceiptType.RECEIPT_TYPE_UNSPECIFIED) {
        _inboundReceiptController.add(
          InboundReceipt(messageId: msgId, fromUserId: from, type: type),
        );
      }
      return;
    }

    if (event == 'message:inbound' && payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      final msgId = map['id']?.toString() ?? '';
      final from = map['from']?.toString() ?? '';
      Uint8List? rawBytes;
      if (map['payload_b64'] is String) {
        rawBytes = Uint8List.fromList(
          base64Decode(map['payload_b64'] as String),
        );
      } else if (map['payload'] is String) {
        rawBytes = Uint8List.fromList(utf8.encode(map['payload'] as String));
      }
      Envelope? env;
      if (rawBytes != null) {
        try {
          env = Envelope.fromBuffer(rawBytes);
        } catch (_) {
          env = null;
        }
      }
      _inboundMessageController.add(
        InboundMessage(
          messageId: msgId.isNotEmpty ? msgId : (env?.messageId ?? ''),
          senderId: from.isNotEmpty ? from : (env?.sourceDeviceId ?? ''),
          envelope: env,
          rawPayload: rawBytes,
        ),
      );
      return;
    }

    if (event == 'group:event' && payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      final type = map['type']?.toString() ?? '';
      final groupId = map['group_id']?.toString() ?? '';
      final rawEpoch = map['epoch'];
      final epoch = rawEpoch is num
          ? rawEpoch.toInt()
          : int.tryParse(rawEpoch?.toString() ?? '') ?? 0;
      final removedUserId = map['removed_user_id']?.toString() ?? '';
      final actorUserId = map['actor_user_id']?.toString() ?? '';
      if (type.isNotEmpty && groupId.isNotEmpty) {
        _inboundGroupEventController.add(
          InboundGroupEvent(
            type: type,
            groupId: groupId,
            epoch: epoch,
            removedUserId: removedUserId,
            actorUserId: actorUserId,
          ),
        );
      }
      return;
    }

    if (event == 'phx_error' || event == 'phx_close') {
      _handleUnexpectedDisconnect();
    }
  }

  void _handleBinaryFrame(Uint8List bytes) {
    final decoded = PhoenixWireCodec.decodeServerBinaryFrame(bytes);
    if (decoded.kind == PhoenixWireCodec.kindReply && decoded.ref != null) {
      final completer = _pendingReplies.remove(decoded.ref);
      if (completer != null && !completer.isCompleted) {
        if (decoded.status == 'ok') {
          completer.complete(<String, dynamic>{});
        } else {
          completer.completeError(
            ChatSocketException(
              decoded.status ?? 'server_error',
              isTerminal: false,
            ),
          );
        }
      }
      return;
    }

    if (decoded.event == 'message:inbound') {
      final env = Envelope.fromBuffer(decoded.payload);
      _inboundMessageController.add(
        InboundMessage(
          messageId: env.messageId,
          senderId: env.sourceDeviceId,
          envelope: env,
          rawPayload: decoded.payload,
        ),
      );
    }
  }

  void _handleSocketError(Object error) {
    _handleUnexpectedDisconnect();
  }

  void _handleSocketDone() {
    _handleUnexpectedDisconnect();
  }

  void _handleUnexpectedDisconnect() {
    if (_disposed || _manualDisconnect) {
      return;
    }
    unawaited(_teardownChannel());
    _setState(SocketConnectionState.disconnected);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_disposed || _manualDisconnect || _reconnectTimer != null) {
      return;
    }
    final shift = min(_reconnectAttempts, 10);
    final delayMs = min(
      _initialReconnectDelay.inMilliseconds * (1 << shift),
      _maxReconnectDelay.inMilliseconds,
    );
    _reconnectAttempts++;

    _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
      _reconnectTimer = null;
      if (!_disposed && !_manualDisconnect && !isConnected) {
        unawaited(
          connect().catchError((_) {
            if (!_disposed && !_manualDisconnect && !isConnected) {
              _scheduleReconnect();
            }
          }),
        );
      }
    });
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      if (isConnected && _channel != null) {
        final frame = jsonEncode(<dynamic>[
          null,
          _nextRef(),
          'phoenix',
          'heartbeat',
          <String, dynamic>{},
        ]);
        try {
          _channel!.sink.add(frame);
        } catch (_) {
          // Next read/done callback handles disconnect.
        }
      }
    });
  }

  Future<void> _teardownChannel() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await _channelSub?.cancel();
    _channelSub = null;
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        await channel.sink.close();
      } catch (_) {}
    }

    for (final completer in _pendingReplies.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          ChatSocketException('Socket closed', isTerminal: false),
        );
      }
    }
    _pendingReplies.clear();
  }

  void _setState(SocketConnectionState next) {
    if (_state != next && !_stateController.isClosed) {
      _state = next;
      _stateController.add(next);
    }
  }

  String _nextRef() {
    _refCounter++;
    return _refCounter.toString();
  }

  static ReceiptType _parseReceiptType(String? raw) {
    switch (raw?.toUpperCase()) {
      case 'SENT':
        return ReceiptType.SENT;
      case 'DELIVERED':
        return ReceiptType.DELIVERED;
      case 'READ':
        return ReceiptType.READ;
      default:
        return ReceiptType.RECEIPT_TYPE_UNSPECIFIED;
    }
  }

  static bool _isTerminalReason(String reason) {
    const terminalReasons = <String>{
      'invalid_envelope',
      'invalid_protobuf',
      'unauthorized',
      'invalid_receipt',
      'invalid_receipt_protobuf',
      'invalid_receipt_type',
      'missing_id',
      'missing_to',
      'missing_payload',
      'invalid_payload_b64',
    };
    return terminalReasons.contains(reason);
  }
}
