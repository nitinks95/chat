import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/signal_engine.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/database/tables.dart';
import 'package:chat_mobile/features/contacts/safety_number_helper.dart';

/// Alias matching domain naming for [ContactEntry] records.
typedef Contact = ContactEntry;

/// Repository managing local contact records, peer identity key pinning,
/// safety number fingerprinting, and identity-change detection.
class ContactRepository {
  ContactRepository({
    required AppDatabase db,
    SignalEngine? crypto,
    Uint8List? ownIdentityKey,
    String? ownUserId,
  })  : _db = db,
        _ownIdentityKey = ownIdentityKey ?? crypto?.identityPublicKey,
        _ownUserId = ownUserId ?? crypto?.userId {
    final ownKey = _ownIdentityKey;
    if (ownKey != null && ownKey.length != SafetyNumberHelper.keyLength) {
      throw ArgumentError.value(
        ownKey.length,
        'ownIdentityKey',
        'Ed25519 identity key must be ${SafetyNumberHelper.keyLength} bytes',
      );
    }
  }

  final AppDatabase _db;
  final Uint8List? _ownIdentityKey;
  final String? _ownUserId;

  /// Creates a contact or updates its [displayName] while preserving any
  /// existing pinned identity key and [VerificationStatus].
  Future<Contact> addContact(String userId, String displayName) {
    _requireNonEmpty(userId, 'userId');
    _requireNonEmpty(displayName, 'displayName');

    return _db.transaction(() async {
      final existing = await _db.contactDao.getContactById(userId);
      final now = DateTime.now().toUtc();
      await _db.contactDao.upsertContact(
        ContactsCompanion.insert(
          userId: userId,
          displayName: displayName,
          identityKey: Value(existing?.identityKey),
          identityKeyFingerprint: Value(existing?.identityKeyFingerprint),
          verificationStatus: Value(
            existing?.verificationStatus ?? VerificationStatus.unverified,
          ),
          updatedAt: Value(now),
        ),
      );
      return (await _db.contactDao.getContactById(userId))!;
    });
  }

  /// Stores [remoteIdentityKey] and its formatted fingerprint for [userId].
  ///
  /// If a different key was previously pinned for [userId], sets
  /// [VerificationStatus.keyChangedAlert] instead of silently trusting the new
  /// key.
  Future<Contact> saveContactKey(
    String userId,
    Uint8List remoteIdentityKey, {
    String? displayName,
  }) {
    _requireNonEmpty(userId, 'userId');
    _requireValidKey(remoteIdentityKey);

    return _db.transaction(() async {
      final existing = await _db.contactDao.getContactById(userId);
      final status = _resolveStatusForKey(existing, remoteIdentityKey);
      return _upsertContactKeyLocked(
        userId: userId,
        remoteIdentityKey: remoteIdentityKey,
        status: status,
        existing: existing,
        displayName: displayName,
      );
    });
  }

  /// Checks [remoteIdentityKey] against the locally pinned identity key for
  /// [userId].
  ///
  /// - Returns the stored status ([VerificationStatus.verified],
  ///   [VerificationStatus.unverified], or [VerificationStatus.keyChangedAlert])
  ///   when the key matches.
  /// - Updates the stored key and flags [VerificationStatus.keyChangedAlert]
  ///   when [remoteIdentityKey] differs from a previously saved key.
  /// - Pins the key as [VerificationStatus.unverified] on first observation.
  Future<VerificationStatus> verifyIdentityKey(
    String userId,
    Uint8List remoteIdentityKey,
  ) {
    _requireNonEmpty(userId, 'userId');
    _requireValidKey(remoteIdentityKey);

    return _db.transaction(() async {
      final existing = await _db.contactDao.getContactById(userId);
      if (existing != null &&
          existing.identityKey != null &&
          _bytesEqual(existing.identityKey!, remoteIdentityKey)) {
        return existing.verificationStatus;
      }

      final status = _resolveStatusForKey(existing, remoteIdentityKey);
      await _upsertContactKeyLocked(
        userId: userId,
        remoteIdentityKey: remoteIdentityKey,
        status: status,
        existing: existing,
      );
      return status;
    });
  }

  /// Marks [userId] as [VerificationStatus.verified] after out-of-band safety
  /// number confirmation.
  Future<Contact> markVerified(String userId) {
    _requireNonEmpty(userId, 'userId');

    return _db.transaction(() async {
      final existing = await _db.contactDao.getContactById(userId);
      if (existing == null) {
        throw StateError('Contact not found: $userId');
      }
      if (existing.identityKey == null) {
        throw StateError(
          'Cannot mark $userId verified without a stored identity key',
        );
      }

      await _db.contactDao.upsertContact(
        ContactsCompanion.insert(
          userId: userId,
          displayName: existing.displayName,
          identityKey: Value(existing.identityKey),
          identityKeyFingerprint: Value(existing.identityKeyFingerprint),
          verificationStatus: const Value(VerificationStatus.verified),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      return (await _db.contactDao.getContactById(userId))!;
    });
  }

  /// Computes or returns the safety number for [userId], or `null` if no
  /// identity key is stored.
  Future<String?> getSafetyNumber(
    String userId, {
    Uint8List? ownKey,
    String? ownId,
    bool formatted = true,
  }) async {
    final contact = await getContact(userId);
    final peerKey = contact?.identityKey;
    if (peerKey == null) {
      return null;
    }

    final resolvedOwnKey = ownKey ?? _ownIdentityKey;
    if (resolvedOwnKey != null) {
      return SafetyNumberHelper.compute(
        ownKey: resolvedOwnKey,
        peerKey: peerKey,
        ownId: ownId ?? _ownUserId ?? '',
        peerId: userId,
        formatted: formatted,
      );
    }

    return contact?.identityKeyFingerprint;
  }

  /// Watches all contacts ordered by display name.
  Stream<List<Contact>> watchContacts() => _db.contactDao.watchContacts();

  /// Fetches a single contact by [userId], or `null` if absent.
  Future<Contact?> getContact(String userId) =>
      _db.contactDao.getContactById(userId);

  Future<Contact> _upsertContactKeyLocked({
    required String userId,
    required Uint8List remoteIdentityKey,
    required VerificationStatus status,
    required Contact? existing,
    String? displayName,
  }) async {
    final keyCopy = Uint8List.fromList(remoteIdentityKey);
    final fingerprint = _computeFingerprint(userId, keyCopy);
    await _db.contactDao.upsertContact(
      ContactsCompanion.insert(
        userId: userId,
        displayName: displayName ?? existing?.displayName ?? userId,
        identityKey: Value(keyCopy),
        identityKeyFingerprint: Value(fingerprint),
        verificationStatus: Value(status),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
    return (await _db.contactDao.getContactById(userId))!;
  }

  String _computeFingerprint(String userId, Uint8List remoteIdentityKey) {
    final ownKey = _ownIdentityKey;
    if (ownKey != null) {
      return SafetyNumberHelper.compute(
        ownKey: ownKey,
        peerKey: remoteIdentityKey,
        ownId: _ownUserId ?? '',
        peerId: userId,
        formatted: true,
      );
    }
    return SafetyNumberHelper.formatFingerprint(remoteIdentityKey);
  }

  static VerificationStatus _resolveStatusForKey(
    Contact? existing,
    Uint8List remoteIdentityKey,
  ) {
    final savedKey = existing?.identityKey;
    if (savedKey == null) {
      return VerificationStatus.unverified;
    }
    if (_bytesEqual(savedKey, remoteIdentityKey)) {
      return existing!.verificationStatus;
    }
    return VerificationStatus.keyChangedAlert;
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) {
      return false;
    }
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static void _requireNonEmpty(String value, String name) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, name, 'Cannot be empty');
    }
  }

  static void _requireValidKey(Uint8List key) {
    if (key.length != SafetyNumberHelper.keyLength) {
      throw ArgumentError.value(
        key.length,
        'remoteIdentityKey',
        'Ed25519 identity key must be ${SafetyNumberHelper.keyLength} bytes',
      );
    }
  }
}
