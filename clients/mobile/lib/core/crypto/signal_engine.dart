import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/crypto_storage_adapter.dart';
import 'package:chat_mobile/core/database/app_database.dart';
import 'package:chat_mobile/core/network/proto/chat_protocol.pb.dart';
import 'package:crypto/crypto.dart' as sync_crypto;
import 'package:cryptography/cryptography.dart';

/// Exception thrown when Signal Protocol verification, session, or AEAD fails.
class SignalCryptoException implements Exception {
  SignalCryptoException(this.message);

  final String message;

  @override
  String toString() => 'SignalCryptoException: $message';
}

/// Cryptographic engine implementing X3DH session establishment, Double Ratchet
/// 1:1 encryption/decryption with skipped-message-key caching, and Signal
/// 60-digit safety number fingerprints over [CryptoStorageAdapter].
class SignalEngine {
  SignalEngine._({
    required this.userId,
    required CryptoStorageAdapter storage,
    required LocalIdentityRecord identity,
    required int defaultOneTimePrekeyCount,
    required Map<String, Uint8List> peerIdentityKeys,
  })  : _storage = storage,
        _identity = identity,
        _defaultOneTimePrekeyCount = defaultOneTimePrekeyCount,
        _peerIdentityKeys = peerIdentityKeys;

  static const int maxSkip = 1000;
  static const int maxSkippedKeysPerSession = 2000;
  static const int maxRetainedSignedPrekeys = 5;
  static const int defaultPrekeyPoolSize = 20;

  static final List<int> _x3dhPrefix = List<int>.filled(32, 0xFF);
  static final List<int> _zeroSalt32 = List<int>.filled(32, 0x00);
  static final List<int> _x3dhInfo = utf8.encode('ChatProtocol_X3DH_v1');
  static final List<int> _rootKdfInfo = utf8.encode('ChatProtocol_DR_Root_v1');
  static final List<int> _msgKeyInfo = utf8.encode('ChatProtocol_DR_Msg_v1');

  // Prime p = 2^255 - 19 for birational Ed25519 -> X25519 public key mapping.
  static final BigInt _curve25519P = (BigInt.one << 255) - BigInt.from(19);

  final Ed25519 _ed25519 = Ed25519();
  final X25519 _x25519 = X25519();
  final AesGcm _aesGcm = AesGcm.with256bits();
  final Hmac _hmacSha256 = Hmac.sha256();
  final Hkdf _hkdf32 = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  final Hkdf _hkdf64 = Hkdf(hmac: Hmac.sha256(), outputLength: 64);

  final String userId;
  final CryptoStorageAdapter _storage;
  final LocalIdentityRecord _identity;
  final int _defaultOneTimePrekeyCount;
  final Map<String, Uint8List> _peerIdentityKeys;
  final Map<String, Future<void>> _peerLocks = <String, Future<void>>{};

  /// Initializes a [SignalEngine] backed by [storage], creating and persisting
  /// a fresh Ed25519 identity keypair if one does not yet exist.
  static Future<SignalEngine> create({
    required String userId,
    required CryptoStorageAdapter storage,
    int defaultOneTimePrekeyCount = defaultPrekeyPoolSize,
  }) async {
    var identity = await storage.loadIdentity();
    if (identity == null) {
      final ed = Ed25519();
      final keyPair = await ed.newKeyPair();
      final extracted = await keyPair.extract();
      identity = LocalIdentityRecord(
        seed: Uint8List.fromList(extracted.bytes),
        publicKey: Uint8List.fromList(extracted.publicKey.bytes),
        activeSignedPrekeyId: 0,
        nextOneTimePrekeyId: 1,
      );
      await storage.saveIdentity(identity);
    }

    final peerKeys = await storage.loadAllPeerIdentityKeys();
    return SignalEngine._(
      userId: userId,
      storage: storage,
      identity: identity,
      defaultOneTimePrekeyCount: defaultOneTimePrekeyCount,
      peerIdentityKeys: peerKeys,
    );
  }

  /// Creates an isolated in-memory [SignalEngine] backed by [AppDatabase.forTesting].
  static Future<SignalEngine> createForTest(String userId) {
    final db = AppDatabase.forTesting();
    return create(
      userId: userId,
      storage: CryptoStorageAdapter.fromDatabase(db),
    );
  }

  /// Local 32-byte Ed25519 public identity key.
  Uint8List get identityPublicKey => Uint8List.fromList(_identity.publicKey);

  /// Generates a fresh signed prekey and pool of one-time prekeys, stores
  /// private records in [CryptoStorageAdapter], and returns the public [PrekeyBundle].
  Future<PrekeyBundle> generatePrekeyBundle({int? oneTimePrekeyCount}) async {
    final opkCount = oneTimePrekeyCount ?? _defaultOneTimePrekeyCount;
    if (opkCount < 0) {
      throw ArgumentError.value(
        opkCount,
        'oneTimePrekeyCount',
        'Cannot be negative',
      );
    }

    final spkId = _identity.activeSignedPrekeyId + 1;
    final spkPair = await _x25519.newKeyPair();
    final spkData = await spkPair.extract();
    final spkPub = Uint8List.fromList(spkData.publicKey.bytes);
    final spkPriv = Uint8List.fromList(spkData.bytes);

    final idKeyPair = await _ed25519.newKeyPairFromSeed(_identity.seed);
    final sig = await _ed25519.sign(spkPub, keyPair: idKeyPair);
    final sigBytes = Uint8List.fromList(sig.bytes);

    await _storage.saveSignedPreKey(
      KeyPairRecord(
        keyId: spkId,
        privateKey: spkPriv,
        publicKey: spkPub,
        signature: sigBytes,
      ),
    );

    _identity.activeSignedPrekeyId = spkId;
    _identity.signedPrekeyIds.insert(0, spkId);
    while (_identity.signedPrekeyIds.length > maxRetainedSignedPrekeys) {
      final evictedId = _identity.signedPrekeyIds.removeLast();
      await _storage.removeSignedPreKey(evictedId);
    }

    final publicOpks = <PrekeyBundle_OneTimePrekey>[];
    for (var i = 0; i < opkCount; i++) {
      final opkId = _identity.nextOneTimePrekeyId++;
      final opkPair = await _x25519.newKeyPair();
      final opkData = await opkPair.extract();
      final opkPub = Uint8List.fromList(opkData.publicKey.bytes);
      final opkPriv = Uint8List.fromList(opkData.bytes);

      await _storage.savePreKey(
        KeyPairRecord(
          keyId: opkId,
          privateKey: opkPriv,
          publicKey: opkPub,
        ),
      );
      publicOpks.add(
        PrekeyBundle_OneTimePrekey(
          keyId: opkId,
          publicKey: opkPub,
        ),
      );
    }

    await _storage.saveIdentity(_identity);

    return PrekeyBundle(
      identityKey: Uint8List.fromList(_identity.publicKey),
      signedPrekey: spkPub,
      signedPrekeySig: sigBytes,
      oneTimePrekeys: publicOpks,
    );
  }

  /// Establishes an outbound X3DH + Double Ratchet session with [recipientId]
  /// using their published [bundle].
  Future<void> initiateSession(String recipientId, PrekeyBundle bundle) {
    return _withPeerLock(recipientId, () async {
      _validateBundleFormat(bundle);

      final peerEdPub = SimplePublicKey(
        bundle.identityKey,
        type: KeyPairType.ed25519,
      );
      final validSig = await _ed25519.verify(
        bundle.signedPrekey,
        signature: Signature(bundle.signedPrekeySig, publicKey: peerEdPub),
      );
      if (!validSig) {
        throw SignalCryptoException(
          'Invalid signed prekey signature for $recipientId',
        );
      }

      final ownIdentityX = await _identityToX25519KeyPair();
      final peerIdentityX = SimplePublicKey(
        _ed25519PublicToX25519(bundle.identityKey),
        type: KeyPairType.x25519,
      );
      final peerSignedPrekey = SimplePublicKey(
        bundle.signedPrekey,
        type: KeyPairType.x25519,
      );

      final ephemeralPair = await _x25519.newKeyPair();
      final ephemeralData = await ephemeralPair.extract();
      final ephemeralPub = Uint8List.fromList(ephemeralData.publicKey.bytes);
      final ephemeralPriv = Uint8List.fromList(ephemeralData.bytes);

      final PrekeyBundle_OneTimePrekey? selectedOpk =
          bundle.oneTimePrekeys.isNotEmpty ? bundle.oneTimePrekeys.first : null;
      SimplePublicKey? peerOpk;
      if (selectedOpk != null) {
        if (selectedOpk.publicKey.length != 32) {
          throw SignalCryptoException('Invalid one-time prekey length');
        }
        peerOpk = SimplePublicKey(
          selectedOpk.publicKey,
          type: KeyPairType.x25519,
        );
      }

      final dh1 = await _dh(ownIdentityX, peerSignedPrekey);
      final dh2 = await _dh(ephemeralPair, peerIdentityX);
      final dh3 = await _dh(ephemeralPair, peerSignedPrekey);
      final dh4 = peerOpk != null ? await _dh(ephemeralPair, peerOpk) : null;

      final sharedSecret = await _deriveX3dhSecret(dh1, dh2, dh3, dh4);

      // RatchetInitAlice: DHs = EK_A, DHr = SPK_B, (RK, CKs) = KDF_RK(SK, DH(DHs, DHr))
      final dhRatchetOut = await _dh(ephemeralPair, peerSignedPrekey);
      final rootStep = await _kdfRoot(sharedSecret, dhRatchetOut);

      final peerIdBytes = Uint8List.fromList(bundle.identityKey);
      final session = DoubleRatchetSessionRecord(
        peerId: recipientId,
        peerIdentityKey: peerIdBytes,
        rootKey: rootStep.rootKey,
        sendChainKey: rootStep.chainKey,
        dhSendPrivateKey: ephemeralPriv,
        dhSendPublicKey: ephemeralPub,
        dhRecvPublicKey: Uint8List.fromList(bundle.signedPrekey),
        pendingPrekey: PendingPrekeyHeader(
          ephemeralKey: ephemeralPub,
          oneTimePrekeyId: selectedOpk?.keyId,
        ),
      );

      await _storage.saveSession(recipientId, session);
      await _storage.savePeerIdentityKey(recipientId, peerIdBytes);
      _peerIdentityKeys[recipientId] = peerIdBytes;
    });
  }

  /// Encrypts [plaintext] for [recipientId] using the active Double Ratchet session.
  Future<Encrypted1to1Message> encrypt1to1(
    String recipientId,
    Uint8List plaintext,
  ) {
    return _withPeerLock(recipientId, () async {
      final session = await _storage.loadSession(recipientId);
      if (session == null || session.sendChainKey == null) {
        throw SignalCryptoException(
          'No active 1:1 session for recipient $recipientId',
        );
      }

      final chainStep = await _kdfChain(session.sendChainKey!);
      session.sendChainKey = chainStep.nextChainKey;

      final counter = session.sendCount;
      session.sendCount = counter + 1;

      final headerAad = _buildHeaderAad(
        session.dhSendPublicKey,
        counter,
        session.previousSendCount,
      );
      final ciphertext = await _encryptWithMessageKey(
        chainStep.messageKey,
        plaintext,
        headerAad,
      );

      final msg = Encrypted1to1Message(
        ephemeralKey: Uint8List.fromList(session.dhSendPublicKey),
        counter: counter,
        previousCounter: session.previousSendCount,
        ciphertext: ciphertext,
      );

      final pending = session.pendingPrekey;
      if (pending != null) {
        msg.identityKey = Uint8List.fromList(_identity.publicKey);
        if (pending.oneTimePrekeyId != null) {
          msg.oneTimePrekeyId = pending.oneTimePrekeyId!;
        }
      }

      await _storage.saveSession(recipientId, session);
      return msg;
    });
  }

  /// Decrypts an incoming [Encrypted1to1Message] from [senderId], handling
  /// X3DH responder initialization and out-of-order skipped message keys.
  Future<Uint8List> decrypt1to1(
    String senderId,
    Encrypted1to1Message message,
  ) {
    return _withPeerLock(senderId, () async {
      if (message.ephemeralKey.length != 32) {
        throw SignalCryptoException('Invalid ephemeral key length');
      }
      if (message.ciphertext.length < 28) {
        throw SignalCryptoException('Ciphertext too short');
      }

      final existingSession = await _storage.loadSession(senderId);

      // 1. Try existing Double Ratchet session first.
      if (existingSession != null) {
        final working = existingSession.copy();
        try {
          final plaintext = await _ratchetDecrypt(working, message);
          await _storage.saveSession(senderId, working);
          return plaintext;
        } on SignalCryptoException catch (existingErr) {
          // Reject replayed or duplicate handshake ephemeral keys.
          if (message.hasIdentityKey() &&
              (working.hasSeenHandshakeEphemeral(message.ephemeralKey) ||
                  _storage.hasSeenHandshakeEphemeralKey(message.ephemeralKey))) {
            throw SignalCryptoException(
              'Replayed or duplicate handshake ephemeral key for peer $senderId',
            );
          }

          // Only allow X3DH re-initiation when a genuine new handshake arrives
          // (new ephemeral key, counter == 0, and OPK not already consumed).
          final canAttemptNewHandshake = message.hasIdentityKey() &&
              message.counter == 0 &&
              (working.lastHandshakeEphemeralKey == null ||
                  !_bytesEqual(
                    working.lastHandshakeEphemeralKey!,
                    message.ephemeralKey,
                  ));
          if (!canAttemptNewHandshake) {
            rethrow;
          }
          try {
            return await _decryptWithNewHandshake(
              senderId,
              message,
              existingSession: working,
            );
          } on SignalCryptoException {
            throw existingErr;
          }
        }
      }

      // 2. No session yet: must be a valid X3DH prekey message.
      if (!message.hasIdentityKey()) {
        throw SignalCryptoException(
          'No session exists for $senderId and message lacks X3DH identity key',
        );
      }

      if (_storage.hasSeenHandshakeEphemeralKey(message.ephemeralKey)) {
        throw SignalCryptoException(
          'Replayed or duplicate handshake ephemeral key for peer $senderId',
        );
      }

      return _decryptWithNewHandshake(senderId, message);
    });
  }

  /// Computes a symmetric, formatted 60-digit Signal safety number (12 groups
  /// of 5 digits) between [ownId] and [otherId].
  String calculateSafetyNumber(String ownId, String otherId) {
    final ownKey =
        ownId == userId ? _identity.publicKey : _peerIdentityKeys[ownId];
    if (ownKey == null) {
      throw SignalCryptoException('No identity key known for $ownId');
    }

    final otherKey =
        otherId == userId ? _identity.publicKey : _peerIdentityKeys[otherId];
    if (otherKey == null) {
      throw SignalCryptoException('No identity key known for $otherId');
    }

    return computeNumericFingerprint(
      ownId,
      ownKey,
      otherId,
      otherKey,
      formatted: true,
    );
  }

  /// Computes a symmetric Signal numeric fingerprint for two `(id, identityKey)`
  /// pairs, formatted either as 12 space-separated 5-digit groups or 60 digits.
  static String computeNumericFingerprint(
    String idA,
    List<int> keyA,
    String idB,
    List<int> keyB, {
    bool formatted = true,
  }) {
    final halfA = _fingerprintHalf(idA, keyA);
    final halfB = _fingerprintHalf(idB, keyB);
    final combined =
        halfA.compareTo(halfB) <= 0 ? '$halfA$halfB' : '$halfB$halfA';

    if (!formatted) {
      return combined;
    }

    final groups = <String>[];
    for (var i = 0; i < combined.length; i += 5) {
      groups.add(combined.substring(i, i + 5));
    }
    return groups.join(' ');
  }

  static String _fingerprintHalf(String userId, List<int> publicKey) {
    const iterations = 5200;
    final idBytes = utf8.encode(userId);
    final initial = BytesBuilder(copy: false)
      ..add(const <int>[0x00, 0x00])
      ..add(publicKey)
      ..add(idBytes);

    var digest = sync_crypto.sha512.convert(initial.toBytes()).bytes;
    for (var i = 1; i < iterations; i++) {
      final step = BytesBuilder(copy: false)
        ..add(digest)
        ..add(publicKey);
      digest = sync_crypto.sha512.convert(step.toBytes()).bytes;
    }

    final buffer = StringBuffer();
    for (var i = 0; i < 6; i++) {
      final offset = i * 5;
      final value = (digest[offset] << 32) |
          (digest[offset + 1] << 24) |
          (digest[offset + 2] << 16) |
          (digest[offset + 3] << 8) |
          digest[offset + 4];
      buffer.write((value % 100000).toString().padLeft(5, '0'));
    }
    return buffer.toString();
  }

  Future<Uint8List> _decryptWithNewHandshake(
    String senderId,
    Encrypted1to1Message message, {
    DoubleRatchetSessionRecord? existingSession,
  }) async {
    if (message.identityKey.length != 32) {
      throw SignalCryptoException('Invalid sender identity key length');
    }

    KeyPairRecord? opkRecord;
    if (message.hasOneTimePrekeyId()) {
      opkRecord = await _storage.loadPreKey(message.oneTimePrekeyId);
      if (opkRecord == null) {
        throw SignalCryptoException(
          'Missing or already consumed one-time prekey ${message.oneTimePrekeyId}',
        );
      }
    }

    final spkIds = List<int>.from(_identity.signedPrekeyIds);
    if (spkIds.isEmpty && _identity.activeSignedPrekeyId > 0) {
      spkIds.add(_identity.activeSignedPrekeyId);
    }
    if (spkIds.isEmpty) {
      throw SignalCryptoException('No local signed prekey available');
    }

    final ownIdentityX = await _identityToX25519KeyPair();
    final peerIdentityX = SimplePublicKey(
      _ed25519PublicToX25519(message.identityKey),
      type: KeyPairType.x25519,
    );
    final peerEphemeral = SimplePublicKey(
      message.ephemeralKey,
      type: KeyPairType.x25519,
    );

    SignalCryptoException? lastError;
    for (final spkId in spkIds) {
      final spkRecord = await _storage.loadSignedPreKey(spkId);
      if (spkRecord == null) {
        continue;
      }

      final spkPair = await _x25519.newKeyPairFromSeed(spkRecord.privateKey);
      final dh1 = await _dh(spkPair, peerIdentityX);
      final dh2 = await _dh(ownIdentityX, peerEphemeral);
      final dh3 = await _dh(spkPair, peerEphemeral);
      Uint8List? dh4;
      if (opkRecord != null) {
        final opkPair = await _x25519.newKeyPairFromSeed(opkRecord.privateKey);
        dh4 = await _dh(opkPair, peerEphemeral);
      }

      final sharedSecret = await _deriveX3dhSecret(dh1, dh2, dh3, dh4);
      final candidateSession = DoubleRatchetSessionRecord(
        peerId: senderId,
        peerIdentityKey: Uint8List.fromList(message.identityKey),
        rootKey: sharedSecret,
        dhSendPrivateKey: Uint8List.fromList(spkRecord.privateKey),
        dhSendPublicKey: Uint8List.fromList(spkRecord.publicKey),
        lastHandshakeEphemeralKey: Uint8List.fromList(message.ephemeralKey),
        seenHandshakeEphemeralKeys: existingSession != null
            ? List<Uint8List>.from(existingSession.seenHandshakeEphemeralKeys)
            : <Uint8List>[],
      );
      candidateSession.recordHandshakeEphemeral(message.ephemeralKey);

      try {
        final plaintext = await _ratchetDecrypt(candidateSession, message);
        await _storage.saveSession(senderId, candidateSession);
        _storage.recordHandshakeEphemeralKey(message.ephemeralKey);
        final peerIdBytes = Uint8List.fromList(message.identityKey);
        await _storage.savePeerIdentityKey(senderId, peerIdBytes);
        _peerIdentityKeys[senderId] = peerIdBytes;
        if (opkRecord != null) {
          await _storage.removePreKey(opkRecord.keyId);
        }
        return plaintext;
      } on SignalCryptoException catch (err) {
        lastError = err;
      }
    }

    throw lastError ??
        SignalCryptoException(
            'Failed to initialize X3DH session for $senderId');
  }

  Future<Uint8List> _ratchetDecrypt(
    DoubleRatchetSessionRecord session,
    Encrypted1to1Message message,
  ) async {
    // 1. Check skipped message keys buffer first.
    final skippedKeyIndex = _skippedKeyMapKey(
      message.ephemeralKey,
      message.counter,
    );
    final skippedMk = session.skippedMessageKeys[skippedKeyIndex];
    if (skippedMk != null) {
      final headerAad = _buildHeaderAad(
        message.ephemeralKey,
        message.counter,
        message.previousCounter,
      );
      final plaintext = await _decryptWithMessageKey(
        skippedMk,
        message.ciphertext,
        headerAad,
      );
      session.skippedMessageKeys.remove(skippedKeyIndex);
      return plaintext;
    }

    // 2. Perform a DH ratchet step if the sender's ratchet public key advanced.
    if (session.dhRecvPublicKey == null ||
        !_bytesEqual(message.ephemeralKey, session.dhRecvPublicKey!)) {
      if (session.dhRecvPublicKey != null && session.recvChainKey != null) {
        await _skipMessageKeys(session, until: message.previousCounter);
      }
      await _dhRatchetStep(session, Uint8List.fromList(message.ephemeralKey));
    }

    // 3. Skip ahead within the active receiving chain for out-of-order delivery.
    await _skipMessageKeys(session, until: message.counter);

    if (message.counter < session.recvCount) {
      throw SignalCryptoException(
        'Message key for counter ${message.counter} already consumed',
      );
    }

    final recvChain = session.recvChainKey;
    if (recvChain == null) {
      throw SignalCryptoException('Missing receiving chain key');
    }

    final chainStep = await _kdfChain(recvChain);
    session.recvChainKey = chainStep.nextChainKey;
    session.recvCount = session.recvCount + 1;

    final headerAad = _buildHeaderAad(
      message.ephemeralKey,
      message.counter,
      message.previousCounter,
    );
    return _decryptWithMessageKey(
      chainStep.messageKey,
      message.ciphertext,
      headerAad,
    );
  }

  Future<void> _dhRatchetStep(
    DoubleRatchetSessionRecord session,
    Uint8List remoteRatchetPub,
  ) async {
    session.previousSendCount = session.sendCount;
    session.sendCount = 0;
    session.recvCount = 0;
    session.dhRecvPublicKey = remoteRatchetPub;
    session.pendingPrekey = null;

    final remotePubKey = SimplePublicKey(
      remoteRatchetPub,
      type: KeyPairType.x25519,
    );
    final currentSendPair =
        await _x25519.newKeyPairFromSeed(session.dhSendPrivateKey);
    final recvDh = await _dh(currentSendPair, remotePubKey);
    final recvStep = await _kdfRoot(session.rootKey, recvDh);
    session.rootKey = recvStep.rootKey;
    session.recvChainKey = recvStep.chainKey;

    final newSendPair = await _x25519.newKeyPair();
    final newSendData = await newSendPair.extract();
    session.dhSendPrivateKey = Uint8List.fromList(newSendData.bytes);
    session.dhSendPublicKey = Uint8List.fromList(newSendData.publicKey.bytes);

    final sendDh = await _dh(newSendPair, remotePubKey);
    final sendStep = await _kdfRoot(session.rootKey, sendDh);
    session.rootKey = sendStep.rootKey;
    session.sendChainKey = sendStep.chainKey;
  }

  Future<void> _skipMessageKeys(
    DoubleRatchetSessionRecord session, {
    required int until,
  }) async {
    if (session.recvCount + maxSkip < until) {
      throw SignalCryptoException(
        'Skipped message count exceeds limit ($maxSkip)',
      );
    }
    final recvKey = session.dhRecvPublicKey;
    var chainKey = session.recvChainKey;
    if (recvKey == null || chainKey == null) {
      return;
    }

    while (session.recvCount < until) {
      final step = await _kdfChain(chainKey!);
      chainKey = step.nextChainKey;
      final mapKey = _skippedKeyMapKey(recvKey, session.recvCount);
      session.skippedMessageKeys[mapKey] = step.messageKey;
      if (session.skippedMessageKeys.length > maxSkippedKeysPerSession) {
        session.skippedMessageKeys
            .remove(session.skippedMessageKeys.keys.first);
      }
      session.recvCount = session.recvCount + 1;
    }
    session.recvChainKey = chainKey;
  }

  Future<SimpleKeyPair> _identityToX25519KeyPair() async {
    final hash = await Sha512().hash(_identity.seed);
    final scalar = Uint8List.fromList(hash.bytes.sublist(0, 32));
    scalar[0] &= 0xF8;
    scalar[31] &= 0x7F;
    scalar[31] |= 0x40;
    return _x25519.newKeyPairFromSeed(scalar);
  }

  /// Converts a 32-byte Ed25519 public key (Edwards y with x-sign bit) into
  /// its birationally equivalent 32-byte X25519 Montgomery u-coordinate:
  /// u = (1 + y) * (1 - y)^(-1) mod (2^255 - 19).
  static Uint8List _ed25519PublicToX25519(List<int> edPub) {
    if (edPub.length != 32) {
      throw SignalCryptoException('Ed25519 public key must be 32 bytes');
    }
    final copy = Uint8List.fromList(edPub);
    copy[31] &= 0x7F; // Clear Edwards x sign bit

    var y = BigInt.zero;
    for (var i = 31; i >= 0; i--) {
      y = (y << 8) | BigInt.from(copy[i]);
    }
    if (y >= _curve25519P || y == BigInt.one) {
      throw SignalCryptoException('Invalid Ed25519 identity key point');
    }

    final oneMinusY = (BigInt.one - y) % _curve25519P;
    final positiveOneMinusY =
        oneMinusY.isNegative ? oneMinusY + _curve25519P : oneMinusY;
    final inv = positiveOneMinusY.modInverse(_curve25519P);
    final u = ((BigInt.one + y) * inv) % _curve25519P;
    if (u == BigInt.zero) {
      throw SignalCryptoException('Degenerate Curve25519 identity key point');
    }

    final out = Uint8List(32);
    var temp = u;
    for (var i = 0; i < 32; i++) {
      out[i] = (temp & BigInt.from(0xFF)).toInt();
      temp >>= 8;
    }
    return out;
  }

  Future<Uint8List> _dh(KeyPair localPair, SimplePublicKey remotePub) async {
    final secret = await _x25519.sharedSecretKey(
      keyPair: localPair,
      remotePublicKey: remotePub,
    );
    final bytes = Uint8List.fromList(await secret.extractBytes());
    var allZero = 0;
    for (final b in bytes) {
      allZero |= b;
    }
    if (allZero == 0) {
      throw SignalCryptoException('Rejected low-order Curve25519 public key');
    }
    return bytes;
  }

  Future<Uint8List> _deriveX3dhSecret(
    Uint8List dh1,
    Uint8List dh2,
    Uint8List dh3,
    Uint8List? dh4,
  ) async {
    final ikm = BytesBuilder(copy: false)
      ..add(_x3dhPrefix)
      ..add(dh1)
      ..add(dh2)
      ..add(dh3);
    if (dh4 != null) {
      ikm.add(dh4);
    }
    final derived = await _hkdf32.deriveKey(
      secretKey: SecretKey(ikm.toBytes()),
      nonce: _zeroSalt32,
      info: _x3dhInfo,
    );
    return Uint8List.fromList(derived.bytes);
  }

  Future<({Uint8List rootKey, Uint8List chainKey})> _kdfRoot(
    Uint8List rootKey,
    Uint8List dhOut,
  ) async {
    final derived = await _hkdf64.deriveKey(
      secretKey: SecretKey(dhOut),
      nonce: rootKey,
      info: _rootKdfInfo,
    );
    final bytes = derived.bytes;
    return (
      rootKey: Uint8List.fromList(bytes.sublist(0, 32)),
      chainKey: Uint8List.fromList(bytes.sublist(32, 64)),
    );
  }

  Future<({Uint8List nextChainKey, Uint8List messageKey})> _kdfChain(
    Uint8List chainKey,
  ) async {
    final key = SecretKey(chainKey);
    final mkMac = await _hmacSha256.calculateMac(
      const <int>[0x01],
      secretKey: key,
    );
    final nextCkMac = await _hmacSha256.calculateMac(
      const <int>[0x02],
      secretKey: key,
    );
    return (
      nextChainKey: Uint8List.fromList(nextCkMac.bytes),
      messageKey: Uint8List.fromList(mkMac.bytes),
    );
  }

  Future<Uint8List> _encryptWithMessageKey(
    Uint8List messageKey,
    Uint8List plaintext,
    Uint8List aad,
  ) async {
    final aeadKey = await _deriveAeadKey(messageKey);
    final box = await _aesGcm.encrypt(
      plaintext,
      secretKey: aeadKey,
      aad: aad,
    );
    return box.concatenation();
  }

  Future<Uint8List> _decryptWithMessageKey(
    Uint8List messageKey,
    List<int> payload,
    Uint8List aad,
  ) async {
    try {
      final aeadKey = await _deriveAeadKey(messageKey);
      final box = SecretBox.fromConcatenation(
        payload,
        nonceLength: _aesGcm.nonceLength,
        macLength: _aesGcm.macAlgorithm.macLength,
      );
      final clear = await _aesGcm.decrypt(
        box,
        secretKey: aeadKey,
        aad: aad,
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw SignalCryptoException('Message authentication failed');
    } on ArgumentError catch (err) {
      throw SignalCryptoException('Malformed ciphertext: ${err.message}');
    }
  }

  Future<SecretKey> _deriveAeadKey(Uint8List messageKey) async {
    final derived = await _hkdf32.deriveKey(
      secretKey: SecretKey(messageKey),
      nonce: _zeroSalt32,
      info: _msgKeyInfo,
    );
    return SecretKey(derived.bytes);
  }

  static Uint8List _buildHeaderAad(
    List<int> ephemeralKey,
    int counter,
    int previousCounter,
  ) {
    final out = Uint8List(ephemeralKey.length + 8);
    out.setAll(0, ephemeralKey);
    final view = ByteData.sublistView(out, ephemeralKey.length);
    view.setUint32(0, counter, Endian.big);
    view.setUint32(4, previousCounter, Endian.big);
    return out;
  }

  static void _validateBundleFormat(PrekeyBundle bundle) {
    if (bundle.identityKey.length != 32) {
      throw SignalCryptoException('PrekeyBundle identity_key must be 32 bytes');
    }
    if (bundle.signedPrekey.length != 32) {
      throw SignalCryptoException(
          'PrekeyBundle signed_prekey must be 32 bytes');
    }
    if (bundle.signedPrekeySig.length != 64) {
      throw SignalCryptoException(
        'PrekeyBundle signed_prekey_sig must be 64 bytes',
      );
    }
  }

  static String _skippedKeyMapKey(List<int> dhPub, int counter) {
    final hex = StringBuffer();
    for (final b in dhPub) {
      hex.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return '$hex:$counter';
  }

  static bool _bytesEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  Future<T> _withPeerLock<T>(
    String peerId,
    Future<T> Function() action,
  ) {
    final prev = _peerLocks[peerId] ?? Future<void>.value();
    final completer = Completer<void>();
    final next = prev.whenComplete(() {}).then((_) => completer.future);
    _peerLocks[peerId] = next;

    return prev.whenComplete(() {}).then((_) async {
      try {
        return await action();
      } finally {
        completer.complete();
        if (identical(_peerLocks[peerId], next)) {
          _peerLocks.remove(peerId);
        }
      }
    });
  }
}
