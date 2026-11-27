import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_mobile/core/crypto/signal_engine.dart';

/// Utilities for computing and formatting Signal-style 60-digit safety numbers
/// and identity key fingerprints.
class SafetyNumberHelper {
  const SafetyNumberHelper._();

  static const int keyLength = 32;
  static const int digitCount = 60;
  static const int groupSize = 5;

  /// Computes the symmetric Signal safety number from two 32-byte Ed25519
  /// identity keys using 5,200 rounds of SHA-512.
  ///
  /// Returns 60 digits when [formatted] is `false` (default), or 12
  /// space-separated 5-digit groups (`XXXXX XXXXX ...`) when [formatted] is
  /// `true`.
  static String compute({
    required Uint8List ownKey,
    required Uint8List peerKey,
    String ownId = '',
    String peerId = '',
    bool formatted = false,
  }) {
    if (ownKey.length != keyLength) {
      throw ArgumentError.value(
        ownKey.length,
        'ownKey',
        'Ed25519 identity key must be $keyLength bytes',
      );
    }
    if (peerKey.length != keyLength) {
      throw ArgumentError.value(
        peerKey.length,
        'peerKey',
        'Ed25519 identity key must be $keyLength bytes',
      );
    }
    return SignalEngine.computeNumericFingerprint(
      ownId,
      ownKey,
      peerId,
      peerKey,
      formatted: formatted,
    );
  }

  /// Formats a 60-digit safety number string into 12 space-separated 5-digit
  /// groups (`XXXXX XXXXX ...`).
  static String formatDigits(String digits) {
    if (!RegExp(r'^\d{60}$').hasMatch(digits)) {
      throw ArgumentError.value(
        digits.length,
        'digits',
        'Safety number must contain exactly $digitCount ASCII digits',
      );
    }
    final groups = <String>[];
    for (var i = 0; i < digitCount; i += groupSize) {
      groups.add(digits.substring(i, i + groupSize));
    }
    return groups.join(' ');
  }

  /// Formats a binary fingerprint or identity key into a human-readable
  /// 12-group 60-digit string (`XXXXX XXXXX ...`).
  ///
  /// Supports 60-byte ASCII digit encodings, 60+ byte raw fingerprint digests,
  /// and shorter raw key material (such as 32-byte Ed25519 identity keys, which
  /// are expanded via 5,200 rounds of SHA-512).
  static String formatFingerprint(Uint8List fingerprint) {
    if (fingerprint.isEmpty) {
      throw ArgumentError.value(
        fingerprint.length,
        'fingerprint',
        'Fingerprint bytes cannot be empty',
      );
    }

    if (fingerprint.length == digitCount &&
        fingerprint.every((b) => b >= 0x30 && b <= 0x39)) {
      return formatDigits(ascii.decode(fingerprint));
    }

    if (fingerprint.length >= digitCount) {
      final groups = <String>[];
      for (var i = 0; i < 12; i++) {
        final offset = i * groupSize;
        final value = (fingerprint[offset] << 32) |
            (fingerprint[offset + 1] << 24) |
            (fingerprint[offset + 2] << 16) |
            (fingerprint[offset + 3] << 8) |
            fingerprint[offset + 4];
        groups.add((value % 100000).toString().padLeft(groupSize, '0'));
      }
      return groups.join(' ');
    }

    return SignalEngine.computeNumericFingerprint(
      '0',
      fingerprint,
      '1',
      fingerprint,
      formatted: true,
    );
  }

  /// Encodes the 60-digit safety number into UTF-8 bytes suitable for QR code
  /// payloads.
  static Uint8List toQrBytes({
    required Uint8List ownKey,
    required Uint8List peerKey,
    String ownId = '',
    String peerId = '',
  }) {
    final digits = compute(
      ownKey: ownKey,
      peerKey: peerKey,
      ownId: ownId,
      peerId: peerId,
      formatted: false,
    );
    return Uint8List.fromList(utf8.encode(digits));
  }
}
