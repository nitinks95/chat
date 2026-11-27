import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/features/contacts/contact_repository.dart';
import 'package:chat_mobile/features/contacts/safety_number_helper.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('SafetyNumberHelper', () {
    final aliceKey = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
    final bobKey = Uint8List.fromList(List<int>.generate(32, (i) => 255 - i));

    test('computes symmetric 60-digit safety numbers and 12-group format', () {
      final ab = SafetyNumberHelper.compute(ownKey: aliceKey, peerKey: bobKey);
      final ba = SafetyNumberHelper.compute(ownKey: bobKey, peerKey: aliceKey);

      expect(ab, equals(ba));
      expect(ab.length, 60);
      expect(RegExp(r'^\d{60}$').hasMatch(ab), isTrue);

      final formatted = SafetyNumberHelper.compute(
        ownKey: aliceKey,
        peerKey: bobKey,
        formatted: true,
      );
      expect(formatted.length, 71);
      expect(RegExp(r'^(\d{5} ){11}\d{5}$').hasMatch(formatted), isTrue);
      expect(formatted.replaceAll(' ', ''), equals(ab));
    });

    test('matches SignalEngine 5200-round SHA-512 fingerprint when IDs given',
        () {
      final viaHelper = SafetyNumberHelper.compute(
        ownKey: aliceKey,
        peerKey: bobKey,
        ownId: 'alice',
        peerId: 'bob',
        formatted: true,
      );
      final viaEngine = SignalEngine.computeNumericFingerprint(
        'alice',
        aliceKey,
        'bob',
        bobKey,
        formatted: true,
      );
      expect(viaHelper, equals(viaEngine));
    });

    test('formatFingerprint handles raw keys, raw 60-byte chunks, and digits',
        () {
      final fromKey = SafetyNumberHelper.formatFingerprint(aliceKey);
      expect(RegExp(r'^(\d{5} ){11}\d{5}$').hasMatch(fromKey), isTrue);
      expect(
        SafetyNumberHelper.formatFingerprint(aliceKey),
        equals(fromKey),
      );
      expect(
        SafetyNumberHelper.formatFingerprint(bobKey),
        isNot(equals(fromKey)),
      );

      final digits60 =
          SafetyNumberHelper.compute(ownKey: aliceKey, peerKey: bobKey);
      final fromAscii = SafetyNumberHelper.formatFingerprint(
        Uint8List.fromList(utf8.encode(digits60)),
      );
      expect(RegExp(r'^(\d{5} ){11}\d{5}$').hasMatch(fromAscii), isTrue);
      expect(fromAscii.replaceAll(' ', ''), equals(digits60));

      final raw60 = Uint8List.fromList(List<int>.generate(60, (i) => i * 3));
      final fromRaw60 = SafetyNumberHelper.formatFingerprint(raw60);
      expect(RegExp(r'^(\d{5} ){11}\d{5}$').hasMatch(fromRaw60), isTrue);

      final qrBytes =
          SafetyNumberHelper.toQrBytes(ownKey: aliceKey, peerKey: bobKey);
      expect(utf8.decode(qrBytes), equals(digits60));
    });

    test('rejects invalid key lengths and empty fingerprints', () {
      expect(
        () => SafetyNumberHelper.compute(
          ownKey: Uint8List(16),
          peerKey: bobKey,
        ),
        throwsArgumentError,
      );
      expect(
        () => SafetyNumberHelper.compute(
          ownKey: aliceKey,
          peerKey: Uint8List(31),
        ),
        throwsArgumentError,
      );
      expect(
        () => SafetyNumberHelper.formatFingerprint(Uint8List(0)),
        throwsArgumentError,
      );
    });
  });

  group('ContactRepository', () {
    late AppDatabase db;
    final aliceKey = Uint8List.fromList(List<int>.filled(32, 9));

    setUp(() {
      db = AppDatabase.forTesting();
    });

    tearDown(() async {
      await db.close();
    });

    test('formats safety number and detects key change', () async {
      final repo = ContactRepository(db: db);
      final ik1 = Uint8List.fromList(List.filled(32, 1));
      await repo.saveContactKey('bob', ik1);
      final num1 = SafetyNumberHelper.compute(ownKey: aliceKey, peerKey: ik1);
      expect(num1.length, 60);

      // Bob's key changes (device reinstall)
      final ik2 = Uint8List.fromList(List.filled(32, 2));
      final status = await repo.verifyIdentityKey('bob', ik2);
      expect(status, VerificationStatus.keyChangedAlert);
    });

    test('adds contacts, updates display name without wiping key, and watches',
        () async {
      final repo = ContactRepository(db: db);
      final emissions = <List<ContactEntry>>[];
      final sub = repo.watchContacts().listen(emissions.add);
      await pumpEventQueue();

      final bob = await repo.addContact('bob', 'Bob');
      expect(bob.userId, 'bob');
      expect(bob.displayName, 'Bob');
      expect(bob.verificationStatus, VerificationStatus.unverified);
      expect(bob.identityKey, isNull);

      final alice = await repo.addContact('alice', 'Alice');
      expect(alice.displayName, 'Alice');

      final ik1 = Uint8List.fromList(List.filled(32, 5));
      await repo.saveContactKey('bob', ik1);
      await repo.markVerified('bob');

      // Updating display name must preserve existing key & verified status.
      final renamedBob = await repo.addContact('bob', 'Bobby');
      expect(renamedBob.displayName, 'Bobby');
      expect(renamedBob.identityKey, equals(ik1));
      expect(renamedBob.verificationStatus, VerificationStatus.verified);

      await pumpEventQueue();
      await sub.cancel();

      expect(
        emissions.last.map((c) => c.displayName).toList(),
        equals(['Alice', 'Bobby']),
      );
      expect(await repo.getContact('unknown'), isNull);
    });

    test('verifies identity keys and handles out-of-band verification lifecycle',
        () async {
      final repo = ContactRepository(
        db: db,
        ownIdentityKey: aliceKey,
        ownUserId: 'alice',
      );
      await repo.addContact('bob', 'Bob');

      final ik1 = Uint8List.fromList(List.filled(32, 11));
      final saved = await repo.saveContactKey('bob', ik1);
      expect(
        saved.identityKeyFingerprint,
        equals(
          SafetyNumberHelper.compute(
            ownKey: aliceKey,
            peerKey: ik1,
            ownId: 'alice',
            peerId: 'bob',
            formatted: true,
          ),
        ),
      );
      expect(
        await repo.verifyIdentityKey('bob', ik1),
        VerificationStatus.unverified,
      );

      final verifiedContact = await repo.markVerified('bob');
      expect(verifiedContact.verificationStatus, VerificationStatus.verified);
      expect(
        await repo.verifyIdentityKey('bob', ik1),
        VerificationStatus.verified,
      );

      // Key change triggers alert and persists keyChangedAlert until re-verified.
      final ik2 = Uint8List.fromList(List.filled(32, 22));
      expect(
        await repo.verifyIdentityKey('bob', ik2),
        VerificationStatus.keyChangedAlert,
      );
      expect(
        await repo.verifyIdentityKey('bob', ik2),
        VerificationStatus.keyChangedAlert,
      );

      final updated = await repo.getContact('bob');
      expect(updated?.identityKey, equals(ik2));
      expect(updated?.verificationStatus, VerificationStatus.keyChangedAlert);
      expect(
        await repo.getSafetyNumber('bob'),
        equals(
          SafetyNumberHelper.compute(
            ownKey: aliceKey,
            peerKey: ik2,
            ownId: 'alice',
            peerId: 'bob',
            formatted: true,
          ),
        ),
      );
      expect(await repo.getSafetyNumber('missing'), isNull);

      // User confirms the new safety number out-of-band.
      final reVerified = await repo.markVerified('bob');
      expect(reVerified.verificationStatus, VerificationStatus.verified);
      expect(
        await repo.verifyIdentityKey('bob', ik2),
        VerificationStatus.verified,
      );
    });

    test('saveContactKey flags keyChangedAlert when replacing a different key',
        () async {
      final repo = ContactRepository(db: db);
      final ik1 = Uint8List.fromList(List.filled(32, 3));
      final ik2 = Uint8List.fromList(List.filled(32, 4));

      await repo.saveContactKey('bob', ik1);
      await repo.markVerified('bob');

      // Re-saving same key keeps verified status.
      final same = await repo.saveContactKey('bob', ik1);
      expect(same.verificationStatus, VerificationStatus.verified);

      // Replacing with a new key raises keyChangedAlert.
      final changed = await repo.saveContactKey('bob', ik2);
      expect(changed.verificationStatus, VerificationStatus.keyChangedAlert);
      expect(changed.identityKey, equals(ik2));
    });

    test('verifyIdentityKey stores unseen contact key as unverified (TOFU)',
        () async {
      final repo = ContactRepository(db: db);
      final ik = Uint8List.fromList(List.filled(32, 7));

      final status = await repo.verifyIdentityKey('charlie', ik);
      expect(status, VerificationStatus.unverified);

      final contact = await repo.getContact('charlie');
      expect(contact, isNotNull);
      expect(contact?.identityKey, equals(ik));
      expect(contact?.identityKeyFingerprint, isNotEmpty);
    });

    test('markVerified throws StateError if contact or key is missing',
        () async {
      final repo = ContactRepository(db: db);
      await expectLater(repo.markVerified('missing'), throwsStateError);

      await repo.addContact('no-key', 'No Key');
      await expectLater(repo.markVerified('no-key'), throwsStateError);
    });
  });
}
