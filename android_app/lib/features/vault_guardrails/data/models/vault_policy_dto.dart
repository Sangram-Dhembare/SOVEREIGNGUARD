import '../../domain/entities/vault_policy.dart';

class VaultPolicyDto {
  const VaultPolicyDto._();

  static VaultPolicy fromJson(Map<String, dynamic> json) {
    int parseInt(String key, [int fallback = 0]) =>
        int.tryParse('${json[key] ?? fallback}') ?? fallback;

    return VaultPolicy(
      deployed: (json['deployed'] as bool?) ?? false,
      vaultAddress: (json['vaultAddress'] as String?) ?? '',
      poolAddress: (json['poolAddress'] as String?) ?? '',
      paused: (json['paused'] as bool?) ?? false,
      autoExecuteLimitSats: parseInt('autoExecuteLimit', 20000),
      perTxLimitSats: parseInt('perTxLimit', 50000),
      dailyCapSats: parseInt('dailyCap', 100000),
      cooldownSeconds: parseInt('cooldownSeconds', 30),
      vaultBalanceSats: parseInt('vaultBalanceSats'),
      dailySpentSats: parseInt('dailySpent'),
      remainingDailyCapSats: parseInt('remainingDailyCap'),
      poolApyBps: parseInt('poolApyBps', 650),
      poolTvlSats: parseInt('poolTvlSats'),
    );
  }

  static DryRunSimulation simulationFromJson(Map<String, dynamic> json) {
    return DryRunSimulation(
      allowed: (json['allowed'] as bool?) ?? false,
      needsEscalation: (json['needsEscalation'] as bool?) ?? false,
      guardCode: (json['guardCode'] as num?)?.toInt() ?? -1,
      reason: (json['reason'] as String?) ?? 'UNKNOWN',
    );
  }
}
