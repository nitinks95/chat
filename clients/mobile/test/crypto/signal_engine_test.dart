import 'dart:convert';

import 'package:chat_mobile/core/crypto/crypto_storage_adapter.dart';
import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SignalEngine X3DH & Double Ratchet', () {
    test(
        'Alice and Bob establish X3DH session and exchange ratcheted messages out of order',
        () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle();
      await aliceEngine.initiateSession('bob', bobBundle);

      // Alice sends M1, M2, M3
      final m1 = await aliceEngine.encrypt1to1('bob', utf8.encode('Message 1'));
      final m2 = await aliceEngine.encrypt1to1('bob', utf8.encode('Message 2'));
      final m3 = await aliceEngine.encrypt1to1('bob', utf8.encode('Message 3'));

      // Bob receives out of order: M2, M3, then M1
      expect(
          utf8.decode(await bobEngine.decrypt1to1('alice', m2)), 'Message 2');
      expect(
          utf8.decode(await bobEngine.decrypt1to1('alice', m3)), 'Message 3');
      expect(
          utf8.decode(await bobEngine.decrypt1to1('alice', m1)), 'Message 1');
    });

    test(
        'supports bidirectional Double Ratchet turns, forward secrecy, and session persistence across reload',
        () async {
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

      final bobBundle = await bob1.generatePrekeyBundle(oneTimePrekeyCount: 5);
      expect(bobBundle.identityKey.length, 32);
      expect(bobBundle.signedPrekey.length, 32);
      expect(bobBundle.signedPrekeySig.length, 64);
      expect(bobBundle.oneTimePrekeys.length, 5);

      await alice1.initiateSession('bob', bobBundle);

      // Turn 1: Alice -> Bob
      final m1 = await alice1.encrypt1to1('bob', utf8.encode('Hello Bob'));
      expect(m1.hasIdentityKey(), isTrue);
      expect(m1.hasOneTimePrekeyId(), isTrue);
      expect(
        utf8.decode(await bob1.decrypt1to1('alice', m1)),
        'Hello Bob',
      );

      // Consumed OPK must be removed from Bob's PreKeyStore
      expect(await bobDb.containsPreKey(m1.oneTimePrekeyId), isFalse);

      // Turn 2: Bob -> Alice (triggers DH ratchet on Bob then Alice)
      final r1 = await bob1.encrypt1to1('alice', utf8.encode('Hi Alice'));
      expect(
        utf8.decode(await alice1.decrypt1to1('bob', r1)),
        'Hi Alice',
      );

      // Turn 3: Alice -> Bob after receiving reply omits initial prekey fields
      final m2 = await alice1.encrypt1to1('bob', utf8.encode('Ratcheted'));
      expect(m2.hasIdentityKey(), isFalse);
      expect(m2.hasOneTimePrekeyId(), isFalse);
      expect(m2.ephemeralKey, isNot(equals(m1.ephemeralKey)));

      // Reload both engines from the same SQLite databases
      final alice2 = await SignalEngine.create(
        userId: 'alice',
        storage: CryptoStorageAdapter.fromDatabase(aliceDb),
      );
      final bob2 = await SignalEngine.create(
        userId: 'bob',
        storage: CryptoStorageAdapter.fromDatabase(bobDb),
      );

      expect(
        utf8.decode(await bob2.decrypt1to1('alice', m2)),
        'Ratcheted',
      );
      final r2 = await bob2.encrypt1to1('alice', utf8.encode('Persisted!'));
      expect(
        utf8.decode(await alice2.decrypt1to1('bob', r2)),
        'Persisted!',
      );
    });

    test('completes X3DH when one-time prekey pool is depleted', () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle(
        oneTimePrekeyCount: 0,
      );
      expect(bobBundle.oneTimePrekeys, isEmpty);

      await aliceEngine.initiateSession('bob', bobBundle);
      final msg = await aliceEngine.encrypt1to1('bob', utf8.encode('No OPK'));
      expect(msg.hasOneTimePrekeyId(), isFalse);

      expect(
        utf8.decode(await bobEngine.decrypt1to1('alice', msg)),
        'No OPK',
      );
    });

    test('handles late initial message arriving after multiple ratchet turns',
        () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle();
      await aliceEngine.initiateSession('bob', bobBundle);

      // Alice sends M1 (counter 0) and M2 (counter 1)
      final m1 = await aliceEngine.encrypt1to1('bob', utf8.encode('Late M1'));
      final m2 = await aliceEngine.encrypt1to1('bob', utf8.encode('First M2'));

      // Bob receives M2, then replies, and Alice advances her DH ratchet
      expect(utf8.decode(await bobEngine.decrypt1to1('alice', m2)), 'First M2');
      final bobReply =
          await bobEngine.encrypt1to1('alice', utf8.encode('Reply'));
      expect(
        utf8.decode(await aliceEngine.decrypt1to1('bob', bobReply)),
        'Reply',
      );
      final m3 = await aliceEngine.encrypt1to1('bob', utf8.encode('Turn 2 M3'));
      expect(
        utf8.decode(await bobEngine.decrypt1to1('alice', m3)),
        'Turn 2 M3',
      );

      // M1 finally arrives after full DH ratchet turn
      expect(utf8.decode(await bobEngine.decrypt1to1('alice', m1)), 'Late M1');
    });

    test('rejects invalid signed prekey signature and tampered ciphertext',
        () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle();
      final badBundle = PrekeyBundle.fromBuffer(bobBundle.writeToBuffer());
      badBundle.signedPrekeySig = List<int>.from(badBundle.signedPrekeySig)
        ..[0] ^= 0xFF;

      await expectLater(
        aliceEngine.initiateSession('bob', badBundle),
        throwsA(isA<SignalCryptoException>()),
      );

      // Valid session, tampered ciphertext and tampered header
      await aliceEngine.initiateSession('bob', bobBundle);
      final validMsg =
          await aliceEngine.encrypt1to1('bob', utf8.encode('Authentic'));

      final tamperedCipher =
          Encrypted1to1Message.fromBuffer(validMsg.writeToBuffer());
      tamperedCipher.ciphertext = List<int>.from(tamperedCipher.ciphertext)
        ..[tamperedCipher.ciphertext.length - 1] ^= 0x01;

      await expectLater(
        bobEngine.decrypt1to1('alice', tamperedCipher),
        throwsA(isA<SignalCryptoException>()),
      );

      final tamperedHeader =
          Encrypted1to1Message.fromBuffer(validMsg.writeToBuffer());
      tamperedHeader.previousCounter = 999;

      await expectLater(
        bobEngine.decrypt1to1('alice', tamperedHeader),
        throwsA(isA<SignalCryptoException>()),
      );
    });

    test(
        'calculates symmetric 60-digit safety numbers and detects identity changes',
        () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');
      final malloryEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle();
      await aliceEngine.initiateSession('bob', bobBundle);

      final initMsg =
          await aliceEngine.encrypt1to1('bob', utf8.encode('Handshake'));
      await bobEngine.decrypt1to1('alice', initMsg);

      final aliceSafety = aliceEngine.calculateSafetyNumber('alice', 'bob');
      final bobSafety = bobEngine.calculateSafetyNumber('bob', 'alice');

      expect(aliceSafety, equals(bobSafety));
      expect(
        RegExp(r'^(\d{5} ){11}\d{5}$').hasMatch(aliceSafety),
        isTrue,
      );
      expect(aliceSafety.replaceAll(' ', '').length, 60);

      // Different identity key produces a different safety number
      final malloryBundle = await malloryEngine.generatePrekeyBundle();
      final alice2 = await SignalEngine.createForTest('alice');
      await alice2.initiateSession('bob', malloryBundle);
      final mallorySafety = alice2.calculateSafetyNumber('alice', 'bob');
      expect(mallorySafety, isNot(equals(aliceSafety)));
    });

    test('rejects duplicate/replayed messages and excessive skip counts',
        () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle();
      await aliceEngine.initiateSession('bob', bobBundle);

      final m1 = await aliceEngine.encrypt1to1('bob', utf8.encode('Once'));
      expect(utf8.decode(await bobEngine.decrypt1to1('alice', m1)), 'Once');

      // Replaying m1 must fail rather than reset session or decrypt twice
      await expectLater(
        bobEngine.decrypt1to1('alice', m1),
        throwsA(isA<SignalCryptoException>()),
      );

      // Excessive counter jump exceeding maxSkip must be rejected
      final forgedSkip =
          await aliceEngine.encrypt1to1('bob', utf8.encode('Hi'));
      final badCounter =
          Encrypted1to1Message.fromBuffer(forgedSkip.writeToBuffer())
            ..counter = SignalEngine.maxSkip + 50;
      await expectLater(
        bobEngine.decrypt1to1('alice', badCounter),
        throwsA(isA<SignalCryptoException>()),
      );
    });

    test(
        'serializes concurrent encrypt1to1 calls cleanly without counter collision',
        () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobEngine = await SignalEngine.createForTest('bob');

      final bobBundle = await bobEngine.generatePrekeyBundle();
      await aliceEngine.initiateSession('bob', bobBundle);

      final ciphertexts = await Future.wait([
        aliceEngine.encrypt1to1('bob', utf8.encode('c0')),
        aliceEngine.encrypt1to1('bob', utf8.encode('c1')),
        aliceEngine.encrypt1to1('bob', utf8.encode('c2')),
      ]);

      expect(ciphertexts.map((m) => m.counter).toList(), [0, 1, 2]);
      for (var i = 0; i < ciphertexts.length; i++) {
        expect(
          utf8.decode(await bobEngine.decrypt1to1('alice', ciphertexts[i])),
          'c$i',
        );
      }
    });

    test('rejects OPK-less X3DH prekey replay attempting session reset', () async {
      final aliceEngine = await SignalEngine.createForTest('alice');
      final bobDb = AppDatabase.forTesting();
      final bobStorage = CryptoStorageAdapter.fromDatabase(bobDb);
      final bobEngine = await SignalEngine.create(
        userId: 'bob',
        storage: bobStorage,
      );

      // Generate bundle with 0 OPKs (OPK-less X3DH)
      final bobBundle = await bobEngine.generatePrekeyBundle(oneTimePrekeyCount: 0);
      expect(bobBundle.oneTimePrekeys.isEmpty, isTrue);

      await aliceEngine.initiateSession('bob', bobBundle);
      final m1 = await aliceEngine.encrypt1to1('bob', utf8.encode('OPK-less init'));
      expect(m1.hasIdentityKey(), isTrue);
      expect(m1.hasOneTimePrekeyId(), isFalse);

      final decrypted = await bobEngine.decrypt1to1('alice', m1);
      expect(utf8.decode(decrypted), 'OPK-less init');

      // Replaying the exact same OPK-less prekey handshake must be rejected
      await expectLater(
        bobEngine.decrypt1to1('alice', m1),
        throwsA(isA<SignalCryptoException>()),
      );

      // Verify identity key fingerprint was stored in contacts
      final contact = await bobDb.contactDao.getContactById('alice');
      expect(contact, isNotNull);
      expect(contact!.identityKeyFingerprint, isNotNull);
      expect(contact.identityKeyFingerprint!.replaceAll(' ', '').length, 60);
    });
  });
}
