import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/core/crypto/attestation_hasher.dart';

void main() {
  const hasher = AttestationHasher();

  group('AttestationHasher', () {
    test('produces identical SHA-256 hex regardless of map key insertion order', () {
      final payloadA = <String, Object?>{
        'target': '0x44569176fb95c275d3f7334327f12c9c795fe850',
        'amountSats': 2000,
        'meta': <String, Object?>{'z': 1, 'a': 2},
      };
      final payloadB = <String, Object?>{
        'meta': <String, Object?>{'a': 2, 'z': 1},
        'amountSats': 2000,
        'target': '0x44569176fb95c275d3f7334327f12c9c795fe850',
      };

      final digestA = hasher.computeSha256Hex(payloadA);
      final digestB = hasher.computeSha256Hex(payloadB);

      expect(digestA, startsWith('0x'));
      expect(digestA.length, 66);
      expect(digestA, equals(digestB));
      expect(hasher.verifySha256Hex(payload: payloadB, expectedHex: digestA), isTrue);
    });

    test('fails verification when payload is tampered with', () {
      final original = <String, Object?>{'target': '0x1111', 'amountSats': 100};
      final tampered = <String, Object?>{'target': '0x1111', 'amountSats': 999};

      final digest = hasher.computeSha256Hex(original);
      expect(
        hasher.verifySha256Hex(payload: tampered, expectedHex: digest),
        isFalse,
      );
    });
  });
}
