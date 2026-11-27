import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/crypto_storage_adapter.dart';
import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/chat_socket_client.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:chat_mobile/features/chat/chat_repository.dart';
import 'package:chat_mobile/features/groups/group_crypto_service.dart';
import 'package:chat_mobile/features/groups/group_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../sync/outbox_worker_test.dart' show MockChatSocketClient;

class QueuedGroupDelivery {
  QueuedGroupDelivery({
    required this.senderId,
    required this.message,
  });

  final String senderId;
  final EncryptedGroupMessage message;
}

class PeerGroupServiceWrapper {
  PeerGroupServiceWrapper({
    required this.cryptoService,
    required this.inbox,
  });

  final GroupCryptoService cryptoService;
  final Map<String, List<QueuedGroupDelivery>> inbox;

  Future<void> createGroup(String groupId, List<String> memberIds) {
    return cryptoService.createGroup(groupId, memberIds);
  }

  Future<EncryptedGroupMessage> sendGroupMessage(
    String groupId,
    String plaintext,
  ) {
    return cryptoService.sendGroupMessage(groupId, plaintext);
  }

  Future<void> onMemberEvicted(String groupId, String memberId) {
    return cryptoService.onMemberEvicted(groupId, memberId);
  }

  Future<bool> isSenderKeyStale(String groupId) {
    return cryptoService.isSenderKeyStale(groupId);
  }

  Future<String> receiveLatest(String groupId) async {
    final queue = inbox[groupId];
    if (queue == null || queue.isEmpty) {
      throw StateError('No inbound group message queued for $groupId');
    }
    final delivery = queue.removeAt(0);
    return cryptoService.processGroupMessage(
      groupId,
      delivery.senderId,
      delivery.message,
    );
  }
}

class TestPeer {
  TestPeer._({
    required this.userId,
    required this.db,
    required this.signalEngine,
    required this.cryptoService,
    required this.groupService,
    required this.inbox,
  });

  static final Map<String, TestPeer> _network = <String, TestPeer>{};

  final String userId;
  final AppDatabase db;
  final SignalEngine signalEngine;
  final GroupCryptoService cryptoService;
  final PeerGroupServiceWrapper groupService;
  final Map<String, List<QueuedGroupDelivery>> inbox;

  static void resetNetwork() {
    _network.clear();
  }

  static Future<TestPeer> create(String userId) async {
    final db = AppDatabase.forTesting();
    final signalEngine = await SignalEngine.create(
      userId: userId,
      storage: CryptoStorageAdapter.fromDatabase(db),
    );
    final inbox = <String, List<QueuedGroupDelivery>>{};

    late final GroupCryptoService cryptoService;
    cryptoService = GroupCryptoService.fromDatabase(
      db: db,
      crypto: signalEngine,
      onSendSkdm: (recipientId, encryptedSkdm) async {
        final peer = _network[recipientId];
        if (peer == null) {
          throw StateError('Unknown peer $recipientId');
        }
        await peer.cryptoService.decryptAndProcessSenderKeyDistribution(
          userId,
          encryptedSkdm,
        );
      },
      onSendGroupMessage: (groupId, message) async {
        final members = await cryptoService.getActiveMembers(groupId);
        for (final memberId in members) {
          if (memberId == userId) continue;
          final peer = _network[memberId];
          if (peer != null) {
            peer.inbox
                .putIfAbsent(groupId, () => <QueuedGroupDelivery>[])
                .add(QueuedGroupDelivery(senderId: userId, message: message));
          }
        }
      },
    );

    final peer = TestPeer._(
      userId: userId,
      db: db,
      signalEngine: signalEngine,
      cryptoService: cryptoService,
      groupService: PeerGroupServiceWrapper(
        cryptoService: cryptoService,
        inbox: inbox,
      ),
      inbox: inbox,
    );

    // Establish 1:1 X3DH sessions with all existing peers in both directions.
    for (final existing in _network.values) {
      final existingBundle = await existing.signalEngine.generatePrekeyBundle();
      await signalEngine.initiateSession(existing.userId, existingBundle);
      final newBundle = await signalEngine.generatePrekeyBundle();
      await existing.signalEngine.initiateSession(userId, newBundle);
    }

    _network[userId] = peer;
    return peer;
  }

  Future<void> dispose() async {
    _network.remove(userId);
    await db.close();
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  tearDown(() {
    TestPeer.resetNetwork();
  });

  group('GroupCryptoService & Lazy Sender Key Rotation', () {
    test(
        'group members exchange messages via Sender Keys; key rotates lazily after member removal',
        () async {
      final alice = await TestPeer.create('alice');
      final bob = await TestPeer.create('bob');
      final charlie = await TestPeer.create('charlie');
      addTearDown(() async {
        await alice.dispose();
        await bob.dispose();
        await charlie.dispose();
      });

      // Alice creates group and sends first message (generates & distributes SKDM via 1:1)
      await alice.groupService.createGroup('g-1', ['bob', 'charlie']);
      await alice.groupService.sendGroupMessage('g-1', 'Welcome');

      expect(await bob.groupService.receiveLatest('g-1'), 'Welcome');
      expect(await charlie.groupService.receiveLatest('g-1'), 'Welcome');

      // Charlie is evicted
      await alice.groupService.onMemberEvicted('g-1', 'charlie');
      expect(await alice.groupService.isSenderKeyStale('g-1'), true);

      // Alice sends next message -> lazily rotates Sender Key and sends SKDM strictly to Bob
      await alice.groupService.sendGroupMessage('g-1', 'Secret update');
      expect(await bob.groupService.receiveLatest('g-1'), 'Secret update');

      // Even if an attacker or stale fan-out delivers the ciphertext to Charlie,
      // Charlie cannot decrypt with the old key.
      final secretCiphertext = await alice.cryptoService
          .sendGroupMessage('g-1', 'Post-eviction confidential');
      expect(await bob.groupService.receiveLatest('g-1'),
          'Post-eviction confidential');
      expect(
        () => charlie.cryptoService
            .processGroupMessage('g-1', 'alice', secretCiphertext),
        throwsA(isA<DecryptionException>()),
      );
    });

    test(
        'verifies lazy rotation defers new SKDM until next send and rotates signing + chain keys',
        () async {
      final aliceDb = AppDatabase.forTesting();
      final bobDb = AppDatabase.forTesting();
      final charlieDb = AppDatabase.forTesting();
      addTearDown(() async {
        await aliceDb.close();
        await bobDb.close();
        await charlieDb.close();
      });

      final aliceSignal = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bobSignal = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      final charlieSignal = await SignalEngine.create(
        userId: 'charlie',
        storage: CryptoStorageAdapter.fromDatabase(charlieDb),
      );

      await aliceSignal.initiateSession(
          'bob', await bobSignal.generatePrekeyBundle());
      await aliceSignal.initiateSession(
          'charlie', await charlieSignal.generatePrekeyBundle());

      final skdmDeliveries = <String, List<Encrypted1to1Message>>{};
      final aliceCrypto = GroupCryptoService.fromDatabase(
        db: aliceDb,
        crypto: aliceSignal,
        onSendSkdm: (recipientId, msg) async {
          skdmDeliveries
              .putIfAbsent(recipientId, () => <Encrypted1to1Message>[])
              .add(msg);
        },
      );
      final bobCrypto = GroupCryptoService.fromDatabase(
        db: bobDb,
        crypto: bobSignal,
      );
      final charlieCrypto = GroupCryptoService.fromDatabase(
        db: charlieDb,
        crypto: charlieSignal,
      );

      await aliceCrypto.createGroup('g-lazy', ['bob', 'charlie']);
      final m1 = await aliceCrypto.sendGroupMessage('g-lazy', 'First');
      expect(skdmDeliveries['bob']?.length, 1);
      expect(skdmDeliveries['charlie']?.length, 1);

      await bobCrypto.decryptAndProcessSenderKeyDistribution(
          'alice', skdmDeliveries['bob']!.last);
      await charlieCrypto.decryptAndProcessSenderKeyDistribution(
          'alice', skdmDeliveries['charlie']!.last);
      expect(await bobCrypto.processGroupMessage('g-lazy', 'alice', m1), 'First');
      expect(
          await charlieCrypto.processGroupMessage('g-lazy', 'alice', m1), 'First');

      final initialRecord =
          await aliceCrypto.loadSenderKeyRecord('g-lazy', 'alice');
      expect(initialRecord, isNotNull);
      expect(initialRecord!.iteration, 1);

      // Second message uses existing Sender Key without re-sending SKDMs.
      final m2 = await aliceCrypto.sendGroupMessage('g-lazy', 'Second');
      expect(m2.iteration, 1);
      expect(skdmDeliveries['bob']?.length, 1);
      expect(skdmDeliveries['charlie']?.length, 1);
      expect(
          await bobCrypto.processGroupMessage('g-lazy', 'alice', m2), 'Second');

      // Evict Charlie: key marked stale, NO SKDMs sent immediately (lazy!).
      await aliceCrypto.onMemberEvicted('g-lazy', 'charlie');
      expect(await aliceCrypto.isSenderKeyStale('g-lazy'), isTrue);
      expect(skdmDeliveries['bob']?.length, 1);
      expect(skdmDeliveries['charlie']?.length, 1);

      // Next send lazily generates brand new chainKey + signingKey and sends ONLY to Bob.
      final m3 = await aliceCrypto.sendGroupMessage('g-lazy', 'After eviction');
      expect(await aliceCrypto.isSenderKeyStale('g-lazy'), isFalse);
      expect(m3.iteration, 0);
      expect(skdmDeliveries['bob']?.length, 2);
      expect(skdmDeliveries['charlie']?.length, 1);

      final rotatedRecord =
          await aliceCrypto.loadSenderKeyRecord('g-lazy', 'alice');
      expect(rotatedRecord, isNotNull);
      expect(rotatedRecord!.signingPublicKey,
          isNot(equals(initialRecord.signingPublicKey)));
      expect(rotatedRecord.chainKey, isNot(equals(initialRecord.chainKey)));

      await bobCrypto.decryptAndProcessSenderKeyDistribution(
          'alice', skdmDeliveries['bob']!.last);
      expect(await bobCrypto.processGroupMessage('g-lazy', 'alice', m3),
          'After eviction');
      expect(
        () => charlieCrypto.processGroupMessage('g-lazy', 'alice', m3),
        throwsA(isA<DecryptionException>()),
      );
    });

    test(
        'supports out-of-order group decryption and rejects replay or tampered ciphertext/signature',
        () async {
      final alice = await TestPeer.create('alice');
      final bob = await TestPeer.create('bob');
      addTearDown(() async {
        await alice.dispose();
        await bob.dispose();
      });

      await alice.groupService.createGroup('g-ooo', ['bob']);
      final m0 = await alice.groupService.sendGroupMessage('g-ooo', 'Msg 0');
      final m1 = await alice.groupService.sendGroupMessage('g-ooo', 'Msg 1');
      final m2 = await alice.groupService.sendGroupMessage('g-ooo', 'Msg 2');

      // Bob receives out of order: m2, then m0, then m1
      expect(
          await bob.cryptoService.processGroupMessage('g-ooo', 'alice', m2),
          'Msg 2');
      expect(
          await bob.cryptoService.processGroupMessage('g-ooo', 'alice', m0),
          'Msg 0');
      expect(
          await bob.cryptoService.processGroupMessage('g-ooo', 'alice', m1),
          'Msg 1');

      // Replay of m1 fails
      expect(
        () => bob.cryptoService.processGroupMessage('g-ooo', 'alice', m1),
        throwsA(isA<DecryptionException>()),
      );

      // Tampered ciphertext or signature fails
      final m3 = await alice.groupService.sendGroupMessage('g-ooo', 'Msg 3');
      final badSig = EncryptedGroupMessage(
        groupId: m3.groupId,
        iteration: m3.iteration,
        ciphertext: m3.ciphertext,
        signature: Uint8List.fromList(List<int>.from(m3.signature)
          ..[0] ^= 0xFF),
      );
      expect(
        () => bob.cryptoService.processGroupMessage('g-ooo', 'alice', badSig),
        throwsA(isA<DecryptionException>()),
      );

      final badCipher = EncryptedGroupMessage(
        groupId: m3.groupId,
        iteration: m3.iteration,
        ciphertext: Uint8List.fromList(List<int>.from(m3.ciphertext)
          ..[m3.ciphertext.length - 1] ^= 0xFF),
        signature: m3.signature,
      );
      expect(
        () =>
            bob.cryptoService.processGroupMessage('g-ooo', 'alice', badCipher),
        throwsA(isA<DecryptionException>()),
      );

      // Valid m3 still decrypts cleanly after rejected tampered attempts
      expect(
          await bob.cryptoService.processGroupMessage('g-ooo', 'alice', m3),
          'Msg 3');
    });

    test('persists Sender Key state across AppDatabase reload', () async {
      final aliceDb = AppDatabase.forTesting();
      final bobDb = AppDatabase.forTesting();
      addTearDown(() async {
        await aliceDb.close();
        await bobDb.close();
      });

      final alice1 = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bob1 = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      await alice1.initiateSession('bob', await bob1.generatePrekeyBundle());

      final skdms = <Encrypted1to1Message>[];
      final aliceGroup1 = GroupCryptoService.fromDatabase(
        db: aliceDb,
        crypto: alice1,
        onSendSkdm: (_, msg) async => skdms.add(msg),
      );
      await aliceGroup1.createGroup('g-persist', ['bob']);
      final m0 = await aliceGroup1.sendGroupMessage('g-persist', 'Before reload');

      final bobGroup1 = GroupCryptoService.fromDatabase(db: bobDb, crypto: bob1);
      await bobGroup1.decryptAndProcessSenderKeyDistribution('alice', skdms.single);
      expect(await bobGroup1.processGroupMessage('g-persist', 'alice', m0),
          'Before reload');

      // Re-instantiate services against the same databases
      final alice2 = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bob2 = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      final aliceGroup2 = GroupCryptoService.fromDatabase(
        db: aliceDb,
        crypto: alice2,
      );
      final bobGroup2 = GroupCryptoService.fromDatabase(db: bobDb, crypto: bob2);

      final m1 = await aliceGroup2.sendGroupMessage('g-persist', 'After reload');
      expect(m1.iteration, 1);
      expect(await bobGroup2.processGroupMessage('g-persist', 'alice', m1),
          'After reload');
    });
  });

  group('GroupRepository End-to-End Integration', () {
    test(
        'handles SKDM over 1:1 E2EE, group message fan-out, group:event eviction, and lazy rotation over ChatSocketClient',
        () async {
      final aliceDb = AppDatabase.forTesting();
      final bobDb = AppDatabase.forTesting();
      final charlieDb = AppDatabase.forTesting();

      final aliceSignal = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bobSignal = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      final charlieSignal = await SignalEngine.create(
        userId: 'charlie',
        storage: CryptoStorageAdapter.fromDatabase(charlieDb),
      );

      await aliceSignal.initiateSession(
          'bob', await bobSignal.generatePrekeyBundle());
      await aliceSignal.initiateSession(
          'charlie', await charlieSignal.generatePrekeyBundle());

      final aliceSocket = MockChatSocketClient(userId: 'alice', autoAck: true)
        ..setConnected(true);
      final bobSocket = MockChatSocketClient(userId: 'bob', autoAck: true)
        ..setConnected(true);
      final charlieSocket =
          MockChatSocketClient(userId: 'charlie', autoAck: true)
            ..setConnected(true);

      // Instantiate ChatRepository alongside GroupRepository to verify SKDM
      // 1:1 envelopes do not collide with 1:1 chat message processing.
      final aliceChatRepo = ChatRepository(
        db: aliceDb,
        crypto: aliceSignal,
        socket: aliceSocket,
      );
      final bobChatRepo = ChatRepository(
        db: bobDb,
        crypto: bobSignal,
        socket: bobSocket,
      );
      final charlieChatRepo = ChatRepository(
        db: charlieDb,
        crypto: charlieSignal,
        socket: charlieSocket,
      );

      final aliceGroupRepo = GroupRepository(
        db: aliceDb,
        crypto: aliceSignal,
        socket: aliceSocket,
      );
      final bobGroupRepo = GroupRepository(
        db: bobDb,
        crypto: bobSignal,
        socket: bobSocket,
      );
      final charlieGroupRepo = GroupRepository(
        db: charlieDb,
        crypto: charlieSignal,
        socket: charlieSocket,
      );

      addTearDown(() async {
        await aliceGroupRepo.dispose();
        await bobGroupRepo.dispose();
        await charlieGroupRepo.dispose();
        await aliceChatRepo.dispose();
        await bobChatRepo.dispose();
        await charlieChatRepo.dispose();
        await aliceSocket.dispose();
        await bobSocket.dispose();
        await charlieSocket.dispose();
        await aliceDb.close();
        await bobDb.close();
        await charlieDb.close();
      });

      var activeServerMembers = <String>{'alice', 'bob', 'charlie'};
      aliceSocket.onEnvelopeSent = (env) {
        if (env.hasEncrypted1to1()) {
          final target = env.destinationId == 'bob' ? bobSocket : charlieSocket;
          target.simulateInboundMessage(
            InboundMessage(
              messageId: env.messageId,
              senderId: 'alice',
              envelope: env,
            ),
          );
        } else if (env.hasEncryptedGroup()) {
          for (final member in activeServerMembers) {
            if (member == 'alice') continue;
            final target = member == 'bob' ? bobSocket : charlieSocket;
            target.simulateInboundMessage(
              InboundMessage(
                messageId: env.messageId,
                senderId: 'alice',
                envelope: env,
              ),
            );
          }
        }
      };

      await aliceGroupRepo.createGroup('g-repo', ['bob', 'charlie'],
          name: 'Core');
      await bobGroupRepo.createGroup('g-repo', ['alice', 'charlie'],
          name: 'Core');
      await charlieGroupRepo.createGroup('g-repo', ['alice', 'bob'],
          name: 'Core');

      final msg1Id =
          await aliceGroupRepo.sendGroupMessage('g-repo', 'Hello Group');
      await pumpEventQueue(times: 30);

      final aliceMsg1 = await aliceDb.messageDao.getMessageById(msg1Id);
      expect(aliceMsg1.status, MessageStatus.sent);
      expect(aliceMsg1.isGroup, isTrue);

      final bobMessages = await bobDb.messageDao.getMessagesForChat('g-repo');
      expect(bobMessages.map((m) => m.content), ['Hello Group']);
      expect(bobMessages.single.status, MessageStatus.delivered);

      final charlieMessages =
          await charlieDb.messageDao.getMessagesForChat('g-repo');
      expect(charlieMessages.map((m) => m.content), ['Hello Group']);

      // Verify ChatRepository did NOT persist SKDM control messages as 1:1 chats.
      expect(await bobDb.messageDao.getMessagesForChat('alice'), isEmpty);
      expect(await charlieDb.messageDao.getMessagesForChat('alice'), isEmpty);

      // Simulate server pushing "group:event" member_removed for Charlie
      activeServerMembers = <String>{'alice', 'bob'};
      aliceSocket.simulateGroupEvent(
        const InboundGroupEvent(
          type: 'member_removed',
          groupId: 'g-repo',
          epoch: 2,
          removedUserId: 'charlie',
          actorUserId: 'alice',
        ),
      );
      await pumpEventQueue(times: 20);

      expect(await aliceGroupRepo.isSenderKeyStale('g-repo'), isTrue);
      final updatedGroup = await aliceGroupRepo.getGroup('g-repo');
      expect(updatedGroup?.epoch, 2);

      // Next send lazily rotates key and sends SKDM strictly to Bob.
      final sentBefore = aliceSocket.sentMessages.length;
      await aliceGroupRepo.sendGroupMessage('g-repo', 'Bob only secret');
      await pumpEventQueue(times: 30);

      final newlySent = aliceSocket.sentMessages.sublist(sentBefore);
      final skdmRecipients = newlySent
          .where((e) => e.hasEncrypted1to1())
          .map((e) => e.destinationId)
          .toList();
      expect(skdmRecipients, ['bob']);

      final bobAfter = await bobDb.messageDao.getMessagesForChat('g-repo');
      expect(
        bobAfter.map((m) => m.content),
        unorderedEquals(['Hello Group', 'Bob only secret']),
      );

      // Duplicate inbound group message suppression: re-delivering msg1Id does
      // not fail Sender Key ratchet or insert a duplicate row.
      final msg1Env = aliceSocket.sentMessages.firstWhere(
        (e) => e.messageId == msg1Id,
      );
      bobSocket.simulateInboundMessage(
        InboundMessage(
          messageId: msg1Id,
          senderId: 'alice',
          envelope: msg1Env,
        ),
      );
      await pumpEventQueue(times: 20);
      expect(
        (await bobDb.messageDao.getMessagesForChat('g-repo')).length,
        2,
      );
    });

    test(
        'persists pending group messages while offline and flushes on reconnect, and decodes group:event over WebSocket',
        () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      WebSocket? serverSocket;
      server.listen((HttpRequest req) async {
        if (WebSocketTransformer.isUpgradeRequest(req)) {
          final ws = await WebSocketTransformer.upgrade(req);
          serverSocket = ws;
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
        }
      });

      final client = ChatSocketClient(
        userId: 'alice',
        deviceId: 'dev-1',
        baseUri: Uri.parse('ws://127.0.0.1:${server.port}/socket/websocket'),
      );
      addTearDown(() => client.dispose());

      final groupEvents = <InboundGroupEvent>[];
      final sub = client.groupEvents.listen(groupEvents.add);
      addTearDown(sub.cancel);

      await client.connect();
      serverSocket!.add(jsonEncode([
        '1',
        null,
        'chat:alice',
        'group:event',
        {
          'type': 'member_removed',
          'group_id': 'g-ws',
          'epoch': 3,
          'removed_user_id': 'charlie',
          'actor_user_id': 'alice',
        },
      ]));
      await pumpEventQueue(times: 20);

      expect(groupEvents.length, 1);
      expect(groupEvents.single.type, 'member_removed');
      expect(groupEvents.single.groupId, 'g-ws');
      expect(groupEvents.single.epoch, 3);
      expect(groupEvents.single.removedUserId, 'charlie');

      // Offline group queue flush on reconnect
      final aliceDb = AppDatabase.forTesting();
      final bobDb = AppDatabase.forTesting();
      final aliceSignal = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bobSignal = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      await aliceSignal.initiateSession(
          'bob', await bobSignal.generatePrekeyBundle());

      final aliceSock = MockChatSocketClient(userId: 'alice', autoAck: true);
      final bobSock = MockChatSocketClient(userId: 'bob', autoAck: true)
        ..setConnected(true);
      final aliceRepo = GroupRepository(
        db: aliceDb,
        crypto: aliceSignal,
        socket: aliceSock,
      );
      final bobRepo = GroupRepository(
        db: bobDb,
        crypto: bobSignal,
        socket: bobSock,
      );
      addTearDown(() async {
        await aliceRepo.dispose();
        await bobRepo.dispose();
        await aliceSock.dispose();
        await bobSock.dispose();
        await aliceDb.close();
        await bobDb.close();
      });

      aliceSock.onEnvelopeSent = (env) {
        bobSock.simulateInboundMessage(
          InboundMessage(
            messageId: env.messageId,
            senderId: 'alice',
            envelope: env,
          ),
        );
      };

      await aliceRepo.createGroup('g-offline', ['bob']);
      await bobRepo.createGroup('g-offline', ['alice']);

      // Send while offline -> persisted as pending, nothing sent over socket
      final offlineId =
          await aliceRepo.sendGroupMessage('g-offline', 'Queued offline');
      expect(
        (await aliceDb.messageDao.getMessageById(offlineId)).status,
        MessageStatus.pending,
      );
      expect(aliceSock.sentMessages, isEmpty);

      // Reconnect -> GroupRepository flushes pending group message
      aliceSock.setConnected(true);
      await pumpEventQueue(times: 30);

      expect(
        (await aliceDb.messageDao.getMessageById(offlineId)).status,
        MessageStatus.sent,
      );
      final bobMsgs = await bobDb.messageDao.getMessagesForChat('g-offline');
      expect(bobMsgs.map((m) => m.content), ['Queued offline']);
    });

    test(
        'retries failed initial SKDM distribution atomically, handles concurrent multi-group sends without ID race, and ignores self-echoed messages',
        () async {
      // 1. Atomic initial SKDM distribution: partial failure keeps senderKeyStale=true
      //    and does not strand recipients on retry.
      final aliceDb = AppDatabase.forTesting();
      final bobDb = AppDatabase.forTesting();
      final charlieDb = AppDatabase.forTesting();
      addTearDown(() async {
        await aliceDb.close();
        await bobDb.close();
        await charlieDb.close();
      });

      final aliceSignal = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bobSignal = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );
      final charlieSignal = await SignalEngine.create(
        userId: 'charlie',
        storage: CryptoStorageAdapter.fromDatabase(charlieDb),
      );
      await aliceSignal.initiateSession(
          'bob', await bobSignal.generatePrekeyBundle());
      await aliceSignal.initiateSession(
          'charlie', await charlieSignal.generatePrekeyBundle());

      var failCharlieOnce = true;
      final bobSkdms = <Encrypted1to1Message>[];
      final charlieSkdms = <Encrypted1to1Message>[];
      final aliceCrypto = GroupCryptoService.fromDatabase(
        db: aliceDb,
        crypto: aliceSignal,
        onSendSkdm: (recipientId, msg) async {
          if (recipientId == 'charlie' && failCharlieOnce) {
            failCharlieOnce = false;
            throw ChatSocketException('Transient SKDM failure',
                isTerminal: false);
          }
          if (recipientId == 'bob') {
            bobSkdms.add(msg);
          } else {
            charlieSkdms.add(msg);
          }
        },
      );
      final bobCrypto =
          GroupCryptoService.fromDatabase(db: bobDb, crypto: bobSignal);
      final charlieCrypto = GroupCryptoService.fromDatabase(
          db: charlieDb, crypto: charlieSignal);

      await aliceCrypto.createGroup('g-atomic', ['bob', 'charlie']);
      await expectLater(
        () => aliceCrypto.sendGroupMessage('g-atomic', 'Attempt 1'),
        throwsA(isA<ChatSocketException>()),
      );
      expect(await aliceCrypto.isSenderKeyStale('g-atomic'), isTrue);
      expect(
          await aliceCrypto.loadSenderKeyRecord('g-atomic', 'alice'), isNull);

      // Retry succeeds and distributes fresh SKDM to both Bob and Charlie
      final msg = await aliceCrypto.sendGroupMessage('g-atomic', 'Attempt 2');
      expect(await aliceCrypto.isSenderKeyStale('g-atomic'), isFalse);
      expect(bobSkdms.length, 2);
      expect(charlieSkdms.length, 1);

      await bobCrypto.decryptAndProcessSenderKeyDistribution(
          'alice', bobSkdms.last);
      await charlieCrypto.decryptAndProcessSenderKeyDistribution(
          'alice', charlieSkdms.last);
      expect(await bobCrypto.processGroupMessage('g-atomic', 'alice', msg),
          'Attempt 2');
      expect(await charlieCrypto.processGroupMessage('g-atomic', 'alice', msg),
          'Attempt 2');

      // 2. Concurrent multi-group sends preserve distinct messageIds/destinations
      //    and self-echoed inbound frames are ignored.
      final aliceSock = MockChatSocketClient(userId: 'alice', autoAck: true)
        ..setConnected(true);
      final aliceRepo = GroupRepository(
        db: aliceDb,
        crypto: aliceSignal,
        socket: aliceSock,
      );
      addTearDown(() async {
        await aliceRepo.dispose();
        await aliceSock.dispose();
      });

      await aliceRepo.createGroup('g-c1', ['bob']);
      await aliceRepo.createGroup('g-c2', ['charlie']);

      final ids = await Future.wait(<Future<String>>[
        aliceRepo.sendGroupMessage('g-c1', 'Concurrent 1'),
        aliceRepo.sendGroupMessage('g-c2', 'Concurrent 2'),
      ]);
      await pumpEventQueue(times: 30);

      final env1 =
          aliceSock.sentMessages.firstWhere((e) => e.messageId == ids[0]);
      final env2 =
          aliceSock.sentMessages.firstWhere((e) => e.messageId == ids[1]);
      expect(env1.destinationId, 'g-c1');
      expect(env1.encryptedGroup.groupId, 'g-c1');
      expect(env2.destinationId, 'g-c2');
      expect(env2.encryptedGroup.groupId, 'g-c2');

      // Self-echoed inbound message must be ignored without corrupting sender state.
      final beforeEcho =
          await aliceRepo.cryptoService.loadSenderKeyRecord('g-c1', 'alice');
      aliceSock.simulateInboundMessage(
        InboundMessage(
          messageId: env1.messageId,
          senderId: 'alice',
          envelope: env1,
        ),
      );
      await pumpEventQueue(times: 20);
      final afterEcho =
          await aliceRepo.cryptoService.loadSenderKeyRecord('g-c1', 'alice');
      expect(afterEcho?.iteration, beforeEcho?.iteration);
      expect((await aliceDb.messageDao.getMessagesForChat('g-c1')).length, 1);
    });

    test('createGroup preserves senderKeyStale and epoch; onMemberEvicted guards duplicate event', () async {
      final db = AppDatabase.forTesting();
      final signal = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(db),
      );
      final groupCrypto = GroupCryptoService(
        crypto: signal,
        storage: CryptoStorageAdapter.fromDatabase(db),
        groupDao: db.groupDao,
      );

      // Create group at epoch 1
      await groupCrypto.createGroup('g-guard', ['bob', 'charlie'], epoch: 1);
      final g1 = await db.groupDao.getGroupById('g-guard');
      expect(g1!.epoch, 1);
      expect(g1.senderKeyStale, isFalse);

      // Invalidate sender key (marks stale)
      await groupCrypto.invalidateSenderKey('g-guard');
      final gStale = await db.groupDao.getGroupById('g-guard');
      expect(gStale!.senderKeyStale, isTrue);

      // Calling createGroup again does not overwrite senderKeyStale to false or overwrite epoch
      await groupCrypto.createGroup('g-guard', ['bob', 'charlie'], epoch: 1);
      final gPreserved = await db.groupDao.getGroupById('g-guard');
      expect(gPreserved!.senderKeyStale, isTrue);
      expect(gPreserved.epoch, 1);

      // Evict charlie at epoch 2
      await groupCrypto.onMemberEvicted('g-guard', 'charlie', epoch: 2);
      final gEvicted = await db.groupDao.getGroupById('g-guard');
      expect(gEvicted!.epoch, 2);

      // Duplicate eviction event at same epoch 2 does not bump epoch or re-apply
      await groupCrypto.onMemberEvicted('g-guard', 'charlie', epoch: 2);
      final gDuplicate = await db.groupDao.getGroupById('g-guard');
      expect(gDuplicate!.epoch, 2);
    });
  });
}
