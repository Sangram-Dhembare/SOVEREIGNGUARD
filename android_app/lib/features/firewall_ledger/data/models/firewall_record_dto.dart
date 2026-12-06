import '../../domain/entities/firewall_record.dart';

class FirewallRecordDto {
  const FirewallRecordDto._();

  static FirewallRecord fromJson(Map<String, dynamic> json) {
    final rawOutcome = (json['outcome'] as String?) ?? 'BLOCKED';
    final outcome = switch (rawOutcome) {
      'ALLOWED' => FirewallOutcome.allowed,
      'ESCALATED' => FirewallOutcome.escalated,
      _ => FirewallOutcome.blocked,
    };

    final rawPayload =
        (json['canonicalPayload'] as Map?)?.cast<String, Object?>() ??
            const <String, Object?>{};

    return FirewallRecord(
      id: (json['id'] as String?) ?? '',
      timestamp: (json['timestamp'] as String?) ?? '',
      goal: (json['goal'] as String?) ?? '',
      isRedTeam: (json['isRedTeam'] as bool?) ?? false,
      target: (json['target'] as String?) ?? '',
      amountSats: '${json['amountSats'] ?? '0'}',
      outcome: outcome,
      guardCode: (json['guardCode'] as num?)?.toInt() ?? -1,
      reason: (json['reason'] as String?) ?? '',
      decisionHash: (json['decisionHash'] as String?) ?? '',
      canonicalPayload: rawPayload,
      txHash: json['txHash'] as String?,
      explorerUrl: json['explorerUrl'] as String?,
    );
  }
}
