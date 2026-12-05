import 'dart:convert';
import 'package:crypto/crypto.dart';

/// Deterministic canonical JSON + SHA-256 hasher for verifying attestation digests locally in Dart.
class AttestationHasher {
  const AttestationHasher();

  /// Recursively sorts map keys so identical payloads always serialize to the same UTF-8 bytes.
  String canonicalizeJson(Object? value) {
    final normalized = _normalizeValue(value);
    return jsonEncode(normalized);
  }

  /// Returns a `0x`-prefixed lowercase 32-byte SHA-256 hex digest of the canonical payload.
  String computeSha256Hex(Map<String, Object?> payload) {
    final canonical = canonicalizeJson(payload);
    final digest = sha256.convert(utf8.encode(canonical));
    return '0x$digest';
  }

  /// Constant-time-style case-insensitive comparison against an expected `0x`-prefixed hex digest.
  bool verifySha256Hex({
    required Map<String, Object?> payload,
    required String expectedHex,
  }) {
    final actual = _stripHexPrefix(computeSha256Hex(payload)).toLowerCase();
    final expected = _stripHexPrefix(expectedHex.trim()).toLowerCase();
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  Object? _normalizeValue(Object? value) {
    if (value is Map) {
      final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
      return <String, Object?>{
        for (final k in sortedKeys) k: _normalizeValue(value[k]),
      };
    }
    if (value is List) {
      return value.map(_normalizeValue).toList(growable: false);
    }
    return value;
  }

  String _stripHexPrefix(String hex) =>
      hex.startsWith('0x') || hex.startsWith('0X') ? hex.substring(2) : hex;
}
