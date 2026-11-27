import 'dart:io';
import 'dart:typed_data';

import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('AppDatabase persistence and DAOs', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting();
    });

    tearDown(() async {
      await db.close();
    });

    test(
        'inserts pending message and transitions through sent -> delivered -> read',
        () async {
      final msg = MessageEntry(
        id: 'm-1',
        chatId: 'bob',
        senderId: 'alice',
        content: 'hello',
        status: MessageStatus.pending,
        timestamp: DateTime.now(),
        isGroup: false,
      );
      await db.messageDao.insertMessage(msg);
      expect((await db.outboxDao.getPendingMessages()).length, 1);

      await db.messageDao.updateStatus('m-1', MessageStatus.sent);
      expect((await db.outboxDao.getPendingMessages()).length, 0);

      await db.messageDao.updateStatus('m-1', MessageStatus.delivered);
      final fetched = await db.messageDao.getMessageById('m-1');
      expect(fetched.status, MessageStatus.delivered);

      await db.messageDao.updateStatus('m-1', MessageStatus.read);
      final readMsg = await db.messageDao.getMessageById('m-1');
      expect(readMsg.status, MessageStatus.read);

      // Out-of-order delivered receipt must not downgrade read status
      await db.messageDao.updateStatus('m-1', MessageStatus.delivered);
      expect((await db.messageDao.getMessageById('m-1')).status,
          MessageStatus.read);
    });

    test('watchMessagesForChat emits reactive updates ordered by timestamp',
        () async {
      final t1 = DateTime.utc(2026, 11, 26, 10, 0, 0);
      final t2 = DateTime.utc(2026, 11, 26, 10, 0, 5);

      final emissions = <List<MessageEntry>>[];
      final sub =
          db.messageDao.watchMessagesForChat('bob').listen(emissions.add);
      await pumpEventQueue();

      await db.messageDao.insertMessage(
        MessageEntry(
          id: 'm-2',
          chatId: 'bob',
          senderId: 'alice',
          content: 'second',
          status: MessageStatus.pending,
          timestamp: t2,
          isGroup: false,
        ),
      );
      await db.messageDao.insertMessage(
        MessageEntry(
          id: 'm-1',
          chatId: 'bob',
          senderId: 'alice',
          content: 'first',
          status: MessageStatus.pending,
          timestamp: t1,
          isGroup: false,
        ),
      );
      // Unrelated chat should not appear in bob's stream
      await db.messageDao.insertMessage(
        MessageEntry(
          id: 'm-3',
          chatId: 'charlie',
          senderId: 'alice',
          content: 'other chat',
          status: MessageStatus.pending,
          timestamp: t1,
          isGroup: false,
        ),
      );
      await pumpEventQueue();

      await sub.cancel();
      expect(emissions.last.map((m) => m.id).toList(), ['m-1', 'm-2']);
    });

    test('OutboxDao marks messages sent and failed and supports retry',
        () async {
      final t1 = DateTime.utc(2026, 11, 26, 10, 0, 0);
      final t2 = DateTime.utc(2026, 11, 26, 10, 0, 1);

      await db.messageDao.insertMessage(
        MessageEntry(
          id: 'out-1',
          chatId: 'bob',
          senderId: 'alice',
          content: 'first',
          status: MessageStatus.pending,
          timestamp: t1,
          isGroup: false,
        ),
      );
      await db.messageDao.insertMessage(
        MessageEntry(
          id: 'out-2',
          chatId: 'bob',
          senderId: 'alice',
          content: 'second',
          status: MessageStatus.pending,
          timestamp: t2,
          isGroup: false,
        ),
      );

      final pending = await db.outboxDao.getPendingMessages();
      expect(pending.map((m) => m.id).toList(), ['out-1', 'out-2']);

      await db.outboxDao.markSent('out-1');
      expect((await db.messageDao.getMessageById('out-1')).status,
          MessageStatus.sent);

      await db.outboxDao.markFailed('out-2');
      expect((await db.messageDao.getMessageById('out-2')).status,
          MessageStatus.failed);
      expect(await db.outboxDao.getPendingMessages(), isEmpty);

      await db.outboxDao.markPending('out-2');
      expect((await db.outboxDao.getPendingMessages()).map((m) => m.id),
          ['out-2']);
    });

    test('ReceiptDao records and upgrades per-member group receipts', () async {
      final t1 = DateTime.utc(2026, 11, 26, 11, 0, 0);
      final t2 = DateTime.utc(2026, 11, 26, 11, 0, 5);

      await db.receiptDao
          .recordReceipt('gm-1', 'bob', ReceiptType.DELIVERED, t1);
      await db.receiptDao
          .recordReceipt('gm-1', 'charlie', ReceiptType.DELIVERED, t1);

      var receipts = await db.receiptDao.getReceiptsForMessage('gm-1');
      expect(receipts.length, 2);

      // Upgrade bob's receipt to READ; stale DELIVERED later must not downgrade
      await db.receiptDao.recordReceipt('gm-1', 'bob', ReceiptType.READ, t2);
      await db.receiptDao
          .recordReceipt('gm-1', 'bob', ReceiptType.DELIVERED, t1);

      receipts = await db.receiptDao.getReceiptsForMessage('gm-1');
      final bobReceipt = receipts.firstWhere((r) => r.memberId == 'bob');
      final charlieReceipt =
          receipts.firstWhere((r) => r.memberId == 'charlie');
      expect(bobReceipt.receiptType, ReceiptType.READ);
      expect(charlieReceipt.receiptType, ReceiptType.DELIVERED);
      expect(
        () => db.receiptDao.recordReceipt(
          'gm-1',
          'bob',
          ReceiptType.RECEIPT_TYPE_UNSPECIFIED,
          t2,
        ),
        throwsArgumentError,
      );
    });

    test('persists messages and signal records across file-backed reopen',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('chat_db_test_');
      try {
        final dbFile = File('${tempDir.path}/chat.sqlite');
        final db1 = AppDatabase(NativeDatabase(dbFile));
        await db1.messageDao.insertMessage(
          MessageEntry(
            id: 'persist-1',
            chatId: 'bob',
            senderId: 'alice',
            content: 'durable',
            status: MessageStatus.pending,
            timestamp: DateTime.utc(2026, 11, 26, 12, 0),
            isGroup: false,
          ),
        );
        await db1.storeSession('bob', Uint8List.fromList([7, 8, 9]));
        await db1.close();

        final db2 = AppDatabase(NativeDatabase(dbFile));
        final reloaded = await db2.messageDao.getMessageById('persist-1');
        expect(reloaded.content, 'durable');
        expect(reloaded.status, MessageStatus.pending);
        expect(await db2.loadSession('bob'), Uint8List.fromList([7, 8, 9]));
        await db2.close();
      } finally {
        await tempDir.delete(recursive: true);
      }
    });

    test(
        'implements opaque Libsignal binary stores (SessionStore, PreKeyStore, SignedPreKeyStore, SenderKeyStore)',
        () async {
      // Type checks
      expect(db, isA<SessionStore>());
      expect(db, isA<PreKeyStore>());
      expect(db, isA<SignedPreKeyStore>());
      expect(db, isA<SenderKeyStore>());

      // SessionStore
      final sessionBlob = Uint8List.fromList([1, 2, 3, 4, 255]);
      expect(await db.containsSession('bob', deviceId: 1), isFalse);
      await db.storeSession('bob', sessionBlob, deviceId: 1);
      expect(await db.containsSession('bob', deviceId: 1), isTrue);
      expect(await db.loadSession('bob', deviceId: 1), sessionBlob);
      expect(await db.getSubDeviceSessions('bob'), [1]);
      await db.deleteSession('bob', deviceId: 1);
      expect(await db.containsSession('bob', deviceId: 1), isFalse);

      // PreKeyStore
      final preKeyBlob = Uint8List.fromList([10, 20, 30]);
      await db.storePreKey(42, preKeyBlob);
      expect(await db.containsPreKey(42), isTrue);
      expect(await db.loadPreKey(42), preKeyBlob);
      await db.removePreKey(42);
      expect(await db.containsPreKey(42), isFalse);
      expect(await db.loadPreKey(42), isNull);

      // SignedPreKeyStore
      final signedPreKeyBlob = Uint8List.fromList([99, 98, 97]);
      await db.storeSignedPreKey(7, signedPreKeyBlob);
      expect(await db.containsSignedPreKey(7), isTrue);
      expect(await db.loadSignedPreKey(7), signedPreKeyBlob);
      await db.removeSignedPreKey(7);
      expect(await db.containsSignedPreKey(7), isFalse);

      // SenderKeyStore
      final senderKeyBlob = Uint8List.fromList([55, 66, 77, 88]);
      await db.storeSenderKey('group-1', 'alice', senderKeyBlob, deviceId: 1);
      expect(await db.loadSenderKey('group-1', 'alice', deviceId: 1),
          senderKeyBlob);
      await db.deleteSenderKeysForGroup('group-1');
      expect(await db.loadSenderKey('group-1', 'alice', deviceId: 1), isNull);
    });

    test('persists contacts and groups tables', () async {
      final ik = Uint8List.fromList(List<int>.filled(32, 7));
      await db.contactDao.upsertContact(
        ContactsCompanion.insert(
          userId: 'bob',
          displayName: 'Bob',
          identityKey: Value(ik),
          verificationStatus: const Value(VerificationStatus.verified),
        ),
      );
      final contact = await db.contactDao.getContactById('bob');
      expect(contact?.displayName, 'Bob');
      expect(contact?.identityKey, ik);
      expect(contact?.verificationStatus, VerificationStatus.verified);

      await db.groupDao.upsertGroup(
        GroupsCompanion.insert(
          id: 'g-1',
          name: 'Engineering',
          adminIdsJson: '["alice"]',
          memberIdsJson: '["alice","bob"]',
          epoch: const Value(1),
          updatedAt: DateTime.utc(2026, 11, 26, 12, 0),
        ),
      );
      final group = await db.groupDao.getGroupById('g-1');
      expect(group?.name, 'Engineering');
      expect(group?.epoch, 1);
    });

    test('generated protobuf Envelope round-trips cleanly', () {
      final env = Envelope(
        messageId: 'msg-proto-1',
        sourceDeviceId: 'dev-alice',
        destinationId: 'dev-bob',
        timestampMs: Int64(1764160000000),
        receipt: ReceiptMessage(
          messageId: 'msg-proto-1',
          recipientDeviceId: 'dev-bob',
          eventType: ReceiptType.DELIVERED,
          timestampMs: Int64(1764160001000),
        ),
      );
      final decoded = Envelope.fromBuffer(env.writeToBuffer());
      expect(decoded.messageId, 'msg-proto-1');
      expect(decoded.receipt.eventType, ReceiptType.DELIVERED);
    });
  });
}
