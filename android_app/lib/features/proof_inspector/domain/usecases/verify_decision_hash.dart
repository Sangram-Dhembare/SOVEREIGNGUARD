import 'package:flutter/foundation.dart';

import '../../../../core/crypto/attestation_hasher.dart';
import '../../../firewall_ledger/domain/entities/firewall_record.dart';

@immutable
class ProofVerificationResult {
  const ProofVerificationResult({
    required this.computedHash,
    required this.onChainHash,
    required this.canonicalJson,
    required this.isMatch,
  });

  final String computedHash;
  final String onChainHash;
  final String canonicalJson;
  final bool isMatch;
}

class VerifyDecisionHash {
  const VerifyDecisionHash(this._hasher);

  final AttestationHasher _hasher;

  ProofVerificationResult call(FirewallRecord record) {
    final canonicalJson = _hasher.canonicalizeJson(record.canonicalPayload);
    final computedHash = _hasher.computeSha256Hex(record.canonicalPayload);
    final isMatch = _hasher.verifySha256Hex(
      payload: record.canonicalPayload,
      expectedHex: record.decisionHash,
    );
    return ProofVerificationResult(
      computedHash: computedHash,
      onChainHash: record.decisionHash,
      canonicalJson: canonicalJson,
      isMatch: isMatch,
    );
  }
}
