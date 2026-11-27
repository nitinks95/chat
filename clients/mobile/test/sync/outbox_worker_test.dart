import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/crypto_storage_adapter.dart';
import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/chat_socket_client.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:chat_mobile/core/sync/outbox_worker.dart';
import 'package:chat_mobile/features/chat/chat_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

class SentReceiptRecord {
  SentReceiptRecord({
    required this.messageId,
    required this.recipientId,
    required this.type,
  });

  final String messageId;
  final String recipientId;
  final ReceiptType type;
}

class MockChatSocketClient implements ChatSocketClient {
  MockChatSocketClient({
    this.userId = 'alice',
    this.deviceId = 'dev-alice',
    this.autoAck = false,
  });

  @override
  final String userId;

  @override
  final String deviceId;

  bool autoAck;
  int transientFailuresRemaining = 0;
  ChatSocketException? forcedError;

  final List<Envelope> sentMessages = <Envelope>[];
  final List<SentReceiptRecord> sentReceipts = <SentReceiptRecord>[];
  final Map<String, Completer<SendAck>> _pendingAcks =
      <String, Completer<SendAck>>{};

  final StreamController<SocketConnectionState> _stateController =
      StreamController<SocketConnectionState>.broadcast();
  final StreamController<InboundMessage> _inboundMessageController =
      StreamController<InboundMessage>.broadcast();
  final StreamController<InboundReceipt> _inboundReceiptController =
      StreamController<InboundReceipt>.broadcast();
  final StreamController<InboundGroupEvent> _inboundGroupEventController =
      StreamController<InboundGroupEvent>.broadcast();

  SocketConnectionState _state = SocketConnectionState.disconnected;

  /// Optional callback used to route sent envelopes/receipts to a peer mock.
  void Function(Envelope envelope)? onEnvelopeSent;
  void Function(SentReceiptRecord receipt)? onReceiptSent;

  @override
  bool get isConnected => _state == SocketConnectionState.connected;

  @override
  SocketConnectionState get currentState => _state;

  @override
  Stream<SocketConnectionState> get connectionState => _stateController.stream;

  @override
  Stream<InboundMessage> get inboundMessages =>
      _inboundMessageController.stream;

  @override
  Stream<InboundReceipt> get inboundReceipts =>
      _inboundReceiptController.stream;

  @override
  Stream<InboundGroupEvent> get groupEvents =>
      _inboundGroupEventController.stream;

  void setConnected(bool connected) {
    _state = connected
        ? SocketConnectionState.connected
        : SocketConnectionState.disconnected;
    _stateController.add(_state);
  }

  @override
  Future<void> connect() async {
    setConnected(true);
  }

  @override
  Future<void> disconnect() async {
    setConnected(false);
    for (final completer in _pendingAcks.values) {
      if (!completer.isCompleted) {
        completer.completeError(
          ChatSocketException('Socket disconnected', isTerminal: false),
        );
      }
    }
    _pendingAcks.clear();
  }

  @override
  Future<SendAck> sendEnvelope(Envelope envelope) async {
    if (!isConnected) {
      throw ChatSocketException('Socket is disconnected', isTerminal: false);
    }
    if (forcedError != null) {
      throw forcedError!;
    }
    if (transientFailuresRemaining > 0) {
      transientFailuresRemaining--;
      throw ChatSocketException('Transient send failure', isTerminal: false);
    }

    sentMessages.add(envelope);
    onEnvelopeSent?.call(envelope);

    if (autoAck) {
      return SendAck(messageId: envelope.messageId, status: 'ACCEPTED');
    }

    final completer = Completer<SendAck>();
    _pendingAcks[envelope.messageId] = completer;
    return completer.future;
  }

  @override
  Future<SendAck> sendRawMessage({
    required String messageId,
    required String to,
    required Uint8List payload,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<SendAck> sendReceipt({
    required String messageId,
    required String recipientId,
    required ReceiptType type,
    String? recipientDeviceId,
  }) async {
    if (!isConnected) {
      throw ChatSocketException('Socket is disconnected', isTerminal: false);
    }
    final record = SentReceiptRecord(
      messageId: messageId,
      recipientId: recipientId,
      type: type,
    );
    sentReceipts.add(record);
    onReceiptSent?.call(record);
    return SendAck(messageId: messageId, status: 'ACKED');
  }

  void simulateServerAck(String messageId, {String status = 'ACCEPTED'}) {
    final completer = _pendingAcks.remove(messageId);
    if (completer != null && !completer.isCompleted) {
      completer.complete(SendAck(messageId: messageId, status: status));
    }
  }

  void simulateServerReject(String messageId,
      {String reason = 'invalid_envelope', bool isTerminal = true}) {
    final completer = _pendingAcks.remove(messageId);
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        ChatSocketException(reason, isTerminal: isTerminal),
      );
    }
  }

  void simulateInboundMessage(InboundMessage message) {
    _inboundMessageController.add(message);
  }

  void simulateInboundReceipt(InboundReceipt receipt) {
    _inboundReceiptController.add(receipt);
  }

  void simulateGroupEvent(InboundGroupEvent event) {
    _inboundGroupEventController.add(event);
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _stateController.close();
    await _inboundMessageController.close();
    await _inboundReceiptController.close();
    await _inboundGroupEventController.close();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('OutboxWorker & ChatRepository 1:1 messaging', () {
    late AppDatabase aliceDb;
    late AppDatabase bobDb;
    late SignalEngine aliceCrypto;
    late SignalEngine bobCrypto;

    setUp(() async {
      aliceDb = AppDatabase.forTesting();
      bobDb = AppDatabase.forTesting();
      aliceCrypto = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      bobCrypto = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      final bobBundle = await bobCrypto.generatePrekeyBundle();
      await aliceCrypto.initiateSession('bob', bobBundle);
    });

    tearDown(() async {
      await aliceDb.close();
      await bobDb.close();
    });

    test(
        'queues offline message, sends upon socket connect, transitions to sent on ACK',
        () async {
      final mockSocket = MockChatSocketClient(autoAck: false);
      final repo = ChatRepository(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: mockSocket,
      );
      addTearDown(() async {
        await repo.dispose();
        await mockSocket.dispose();
      });

      // Send while offline
      mockSocket.setConnected(false);
      final msgId = await repo.sendMessage('bob', 'offline test');
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.pending,
      );
      expect(mockSocket.sentMessages, isEmpty);

      // Connect socket -> outbox flushes and awaits server ACK
      mockSocket.setConnected(true);
      final flushFuture = repo.outboxWorker.flush();
      await pumpEventQueue();
      expect(mockSocket.sentMessages.length, 1);
      expect(mockSocket.sentMessages.first.messageId, msgId);
      expect(mockSocket.sentMessages.first.destinationId, 'bob');
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.pending,
      );

      // Server replies ACCEPTED
      mockSocket.simulateServerAck(msgId);
      await flushFuture;
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.sent,
      );
    });

    test(
        'suppresses duplicate outbound sends across concurrent flushes and suppresses duplicate inbound deliveries',
        () async {
      final aliceSocket = MockChatSocketClient(userId: 'alice', autoAck: false);
      final bobSocket = MockChatSocketClient(userId: 'bob', autoAck: true);
      final aliceRepo = ChatRepository(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: aliceSocket,
      );
      final bobRepo = ChatRepository(
        db: bobDb,
        crypto: bobCrypto,
        socket: bobSocket,
      );
      addTearDown(() async {
        await aliceRepo.dispose();
        await bobRepo.dispose();
        await aliceSocket.dispose();
        await bobSocket.dispose();
      });

      aliceSocket.setConnected(true);
      bobSocket.setConnected(true);

      final msgId = await aliceRepo.sendMessage('bob', 'only once');
      // Fire multiple concurrent flushes while in-flight
      final f1 = aliceRepo.outboxWorker.flush();
      final f2 = aliceRepo.outboxWorker.flush();
      await pumpEventQueue();
      expect(aliceSocket.sentMessages.length, 1);

      aliceSocket.simulateServerAck(msgId);
      await Future.wait([f1, f2]);
      expect(aliceSocket.sentMessages.length, 1);
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.sent,
      );

      // Deliver same envelope to Bob twice (simulating network duplicate before ACK)
      final sentEnvelope = aliceSocket.sentMessages.single;
      bobSocket.simulateInboundMessage(
        InboundMessage(
          messageId: sentEnvelope.messageId,
          senderId: 'alice',
          envelope: sentEnvelope,
        ),
      );
      bobSocket.simulateInboundMessage(
        InboundMessage(
          messageId: sentEnvelope.messageId,
          senderId: 'alice',
          envelope: sentEnvelope,
        ),
      );
      await pumpEventQueue();

      final bobMessages = await bobDb.messageDao.getMessagesForChat('alice');
      expect(bobMessages.length, 1);
      expect(bobMessages.single.content, 'only once');
      expect(bobMessages.single.status, MessageStatus.delivered);
      // Both deliveries emit DELIVERED receipt so server queue can clear
      expect(
        bobSocket.sentReceipts
            .where((r) =>
                r.messageId == msgId && r.type == ReceiptType.DELIVERED)
            .length,
        2,
      );
    });

    test(
        'retries transient failures with exponential backoff, marks failed after max retries, and supports retryFailed()',
        () async {
      final recordedDelays = <Duration>[];
      final mockSocket = MockChatSocketClient(autoAck: true);
      final worker = OutboxWorker(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: mockSocket,
        maxRetries: 3,
        initialBackoff: const Duration(milliseconds: 50),
        maxBackoff: const Duration(milliseconds: 500),
        delayFn: (d) async {
          recordedDelays.add(d);
        },
      );
      final repo = ChatRepository(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: mockSocket,
        outboxWorker: worker,
      );
      addTearDown(() async {
        await repo.dispose();
        await mockSocket.dispose();
      });

      mockSocket.setConnected(true);
      mockSocket.transientFailuresRemaining = 2;

      final msg1 = await repo.sendMessage('bob', 'retry succeeds');
      await worker.flush();

      expect(recordedDelays, const [
        Duration(milliseconds: 50),
        Duration(milliseconds: 100),
      ]);
      expect(
        (await aliceDb.messageDao.getMessageById(msg1)).status,
        MessageStatus.sent,
      );
      expect(mockSocket.sentMessages.length, 1);

      // Now force transient failures beyond maxRetries -> MessageStatus.failed
      recordedDelays.clear();
      mockSocket.transientFailuresRemaining = 10;
      final msg2 = await repo.sendMessage('bob', 'exhaust retries');
      await worker.flush();

      expect(recordedDelays, const [
        Duration(milliseconds: 50),
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
      ]);
      expect(
        (await aliceDb.messageDao.getMessageById(msg2)).status,
        MessageStatus.failed,
      );

      // Recover connection/server and retryFailed()
      mockSocket.transientFailuresRemaining = 0;
      await worker.retryFailed();
      expect(
        (await aliceDb.messageDao.getMessageById(msg2)).status,
        MessageStatus.sent,
      );
    });

    test(
        'marks terminal server rejection or missing crypto session as failed immediately',
        () async {
      final mockSocket = MockChatSocketClient(autoAck: false);
      final repo = ChatRepository(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: mockSocket,
      );
      addTearDown(() async {
        await repo.dispose();
        await mockSocket.dispose();
      });

      mockSocket.setConnected(true);

      // Missing Signal session for 'charlie' -> terminal failure
      final noSessionMsg = await repo.sendMessage('charlie', 'no session');
      await repo.outboxWorker.flush();
      expect(
        (await aliceDb.messageDao.getMessageById(noSessionMsg)).status,
        MessageStatus.failed,
      );

      // Terminal server rejection
      final badMsg = await repo.sendMessage('bob', 'rejected by server');
      final flushFuture = repo.outboxWorker.flush();
      await pumpEventQueue();
      mockSocket.simulateServerReject(badMsg,
          reason: 'invalid_envelope', isTerminal: true);
      await flushFuture;
      expect(
        (await aliceDb.messageDao.getMessageById(badMsg)).status,
        MessageStatus.failed,
      );
    });

    test(
        'dispatches DELIVERED and READ receipts end-to-end and enforces monotonic status progression',
        () async {
      final aliceSocket = MockChatSocketClient(userId: 'alice', autoAck: true);
      final bobSocket = MockChatSocketClient(userId: 'bob', autoAck: true);

      aliceSocket.onEnvelopeSent = (env) {
        bobSocket.simulateInboundMessage(
          InboundMessage(
            messageId: env.messageId,
            senderId: 'alice',
            envelope: env,
          ),
        );
      };
      bobSocket.onReceiptSent = (receipt) {
        aliceSocket.simulateInboundReceipt(
          InboundReceipt(
            messageId: receipt.messageId,
            fromUserId: 'bob',
            type: receipt.type,
          ),
        );
      };

      final aliceRepo = ChatRepository(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: aliceSocket,
      );
      final bobRepo = ChatRepository(
        db: bobDb,
        crypto: bobCrypto,
        socket: bobSocket,
      );
      addTearDown(() async {
        await aliceRepo.dispose();
        await bobRepo.dispose();
        await aliceSocket.dispose();
        await bobSocket.dispose();
      });

      aliceSocket.setConnected(true);
      bobSocket.setConnected(true);

      final msgId = await aliceRepo.sendMessage('bob', 'hello e2ee');
      await aliceRepo.outboxWorker.flush();
      await pumpEventQueue();

      // Bob decrypted and persisted, then sent DELIVERED -> Alice transitioned to delivered
      final bobMsg = await bobDb.messageDao.getMessageById(msgId);
      expect(bobMsg.content, 'hello e2ee');
      expect(bobMsg.status, MessageStatus.delivered);
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.delivered,
      );

      // Bob marks message read -> Alice transitions to read
      await bobRepo.sendReadReceipt(msgId, 'alice');
      await pumpEventQueue();
      expect(
        (await bobDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.read,
      );
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.read,
      );

      // Late DELIVERED receipt must not downgrade Alice's READ status
      aliceSocket.simulateInboundReceipt(
        const InboundReceipt(
          messageId: 'ignored',
          fromUserId: 'bob',
          type: ReceiptType.DELIVERED,
        ),
      );
      aliceSocket.simulateInboundReceipt(
        InboundReceipt(
          messageId: msgId,
          fromUserId: 'bob',
          type: ReceiptType.DELIVERED,
        ),
      );
      await pumpEventQueue();
      expect(
        (await aliceDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.read,
      );
    });

    test(
        'stamps source userId on Envelope even with custom deviceId and handles sendReadReceipt socket errors gracefully',
        () async {
      final aliceSocket = MockChatSocketClient(
        userId: 'alice',
        deviceId: 'dev-alice-custom',
        autoAck: true,
      );
      final bobSocket = MockChatSocketClient(
        userId: 'bob',
        deviceId: 'dev-bob-custom',
        autoAck: true,
      );

      // Route strictly via binary Envelope bytes (as Phoenix binary push does).
      aliceSocket.onEnvelopeSent = (env) {
        final decoded = Envelope.fromBuffer(env.writeToBuffer());
        bobSocket.simulateInboundMessage(
          InboundMessage(
            messageId: decoded.messageId,
            senderId: decoded.sourceDeviceId,
            envelope: decoded,
          ),
        );
      };

      final aliceRepo = ChatRepository(
        db: aliceDb,
        crypto: aliceCrypto,
        socket: aliceSocket,
        deviceId: 'dev-alice-custom',
      );
      final bobRepo = ChatRepository(
        db: bobDb,
        crypto: bobCrypto,
        socket: bobSocket,
        deviceId: 'dev-bob-custom',
      );
      addTearDown(() async {
        await aliceRepo.dispose();
        await bobRepo.dispose();
        await aliceSocket.dispose();
        await bobSocket.dispose();
      });

      aliceSocket.setConnected(true);
      bobSocket.setConnected(true);

      final msgId = await aliceRepo.sendMessage('bob', 'device-id check');
      await aliceRepo.outboxWorker.flush();
      await pumpEventQueue();

      expect(aliceSocket.sentMessages.single.sourceDeviceId, 'alice');
      final bobMsg = await bobDb.messageDao.getMessageById(msgId);
      expect(bobMsg.senderId, 'alice');
      expect(bobMsg.content, 'device-id check');

      // sendReadReceipt must persist local read status even if socket drops.
      bobSocket.setConnected(false);
      await bobRepo.sendReadReceipt(msgId, 'alice');
      expect(
        (await bobDb.messageDao.getMessageById(msgId)).status,
        MessageStatus.read,
      );
    });
  });

  group('ChatSocketClient Phoenix V2 wire protocol', () {
    test('encodes/decodes Phoenix V2 binary frames and speaks WebSocket channel flow',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      final receivedServerFrames = <dynamic>[];
      WebSocket? serverSocket;

      server.listen((HttpRequest req) async {
        if (WebSocketTransformer.isUpgradeRequest(req)) {
          expect(req.uri.path, '/socket/websocket');
          expect(req.uri.queryParameters['user_id'], 'alice');
          expect(req.uri.queryParameters['device_id'], 'dev-1');
          expect(req.uri.queryParameters['vsn'], '2.0.0');

          final ws = await WebSocketTransformer.upgrade(req);
          serverSocket = ws;
          ws.listen((frame) {
            receivedServerFrames.add(frame);
            if (frame is String) {
              final arr = jsonDecode(frame) as List<dynamic>;
              final joinRef = arr[0];
              final ref = arr[1];
              final topic = arr[2] as String;
              final event = arr[3] as String;
              if (event == 'phx_join') {
                ws.add(jsonEncode([
                  joinRef,
                  ref,
                  topic,
                  'phx_reply',
                  {'status': 'ok', 'response': <String, dynamic>{}},
                ]));
              }
            } else if (frame is List<int>) {
              final decoded = PhoenixWireCodec.decodeClientBinaryPush(
                Uint8List.fromList(frame),
              );
              if (decoded.event == 'message:send') {
                ws.add(jsonEncode([
                  decoded.joinRef,
                  decoded.ref,
                  decoded.topic,
                  'phx_reply',
                  {
                    'status': 'ok',
                    'response': {'status': 'ACCEPTED', 'id': 'msg-ws-1'},
                  },
                ]));
              } else if (decoded.event == 'receipt:ack') {
                ws.add(jsonEncode([
                  decoded.joinRef,
                  decoded.ref,
                  decoded.topic,
                  'phx_reply',
                  {
                    'status': 'ok',
                    'response': {'status': 'ACKED', 'id': 'msg-ws-1'},
                  },
                ]));
              }
            }
          });
        }
      });

      final client = ChatSocketClient(
        userId: 'alice',
        deviceId: 'dev-1',
        baseUri: Uri.parse('ws://127.0.0.1:${server.port}/socket/websocket'),
      );
      addTearDown(() => client.dispose());

      final states = <SocketConnectionState>[];
      final stateSub = client.connectionState.listen(states.add);
      final inboundMsgs = <InboundMessage>[];
      final msgSub = client.inboundMessages.listen(inboundMsgs.add);
      final inboundReceipts = <InboundReceipt>[];
      final receiptSub = client.inboundReceipts.listen(inboundReceipts.add);
      addTearDown(() async {
        await stateSub.cancel();
        await msgSub.cancel();
        await receiptSub.cancel();
      });

      await client.connect();
      await pumpEventQueue();
      expect(client.isConnected, isTrue);
      expect(states, contains(SocketConnectionState.connected));

      // Send binary Envelope and receive ACCEPTED reply
      final env = Envelope(
        messageId: 'msg-ws-1',
        sourceDeviceId: 'alice',
        destinationId: 'bob',
        encrypted1to1: Encrypted1to1Message(
          ephemeralKey: List<int>.filled(32, 1),
          counter: 0,
          previousCounter: 0,
          ciphertext: utf8.encode('opaque'),
        ),
      );
      final ack = await client.sendEnvelope(env);
      expect(ack.status, 'ACCEPTED');
      expect(ack.messageId, 'msg-ws-1');

      // Send binary receipt
      final receiptAck = await client.sendReceipt(
        messageId: 'msg-ws-1',
        recipientId: 'bob',
        type: ReceiptType.READ,
      );
      expect(receiptAck.status, 'ACKED');

      // Server pushes binary message:inbound (Phoenix V2 server binary push)
      final inboundEnv = Envelope(
        messageId: 'msg-in-1',
        sourceDeviceId: 'bob',
        destinationId: 'alice',
        encrypted1to1: Encrypted1to1Message(
          ephemeralKey: List<int>.filled(32, 2),
          counter: 0,
          previousCounter: 0,
          ciphertext: utf8.encode('cipher'),
        ),
      );
      serverSocket!.add(
        PhoenixWireCodec.encodeServerBinaryPush(
          joinRef: '1',
          topic: 'chat:alice',
          event: 'message:inbound',
          payload: Uint8List.fromList(inboundEnv.writeToBuffer()),
        ),
      );

      // Server pushes JSON receipt:inbound
      serverSocket!.add(
        jsonEncode([
          null,
          null,
          'chat:alice',
          'receipt:inbound',
          {'id': 'msg-ws-1', 'from': 'bob', 'type': 'DELIVERED'},
        ]),
      );

      await pumpEventQueue();
      expect(inboundMsgs.length, 1);
      expect(inboundMsgs.single.messageId, 'msg-in-1');
      expect(inboundMsgs.single.senderId, 'bob');
      expect(inboundReceipts.length, 1);
      expect(inboundReceipts.single.messageId, 'msg-ws-1');
      expect(inboundReceipts.single.type, ReceiptType.DELIVERED);
    });

    test('continues reconnect loop across consecutive failed retry attempts',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      var connectionAttempt = 0;
      final reconnected = Completer<void>();

      server.listen((HttpRequest req) async {
        if (WebSocketTransformer.isUpgradeRequest(req)) {
          connectionAttempt++;
          if (connectionAttempt == 2 || connectionAttempt == 3) {
            // Reject two consecutive reconnect attempts before accepting the 4th.
            req.response.statusCode = HttpStatus.serviceUnavailable;
            await req.response.close();
            return;
          }

          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen((frame) {
            if (frame is String) {
              final arr = jsonDecode(frame) as List<dynamic>;
              if (arr[3] == 'phx_join') {
                ws.add(jsonEncode([
                  arr[0],
                  arr[1],
                  arr[2],
                  'phx_reply',
                  {'status': 'ok', 'response': <String, dynamic>{}},
                ]));
              }
            }
          });
          if (connectionAttempt == 1) {
            // Force unexpected disconnect shortly after initial join.
            unawaited(Future<void>.delayed(
              const Duration(milliseconds: 20),
              () => ws.close(),
            ));
          } else if (connectionAttempt >= 4 && !reconnected.isCompleted) {
            reconnected.complete();
          }
        }
      });

      final client = ChatSocketClient(
        userId: 'alice',
        deviceId: 'dev-1',
        baseUri: Uri.parse('ws://127.0.0.1:${server.port}/socket/websocket'),
        initialReconnectDelay: const Duration(milliseconds: 20),
        maxReconnectDelay: const Duration(milliseconds: 40),
      );
      addTearDown(() => client.dispose());

      await client.connect();
      expect(client.isConnected, isTrue);

      await reconnected.future.timeout(const Duration(seconds: 5));
      await pumpEventQueue();
      expect(connectionAttempt, greaterThanOrEqualTo(4));
    });
  });
}
