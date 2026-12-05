import 'package:flutter/foundation.dart';

/// Immutable domain entity representing GuardedVault's on-chain policy & live balances.
@immutable
class VaultPolicy {
  const VaultPolicy({
    required this.deployed,
    required this.vaultAddress,
    required this.poolAddress,
    required this.paused,
    required this.autoExecuteLimitSats,
    required this.perTxLimitSats,
    required this.dailyCapSats,
    required this.cooldownSeconds,
    required this.vaultBalanceSats,
    required this.dailySpentSats,
    required this.remainingDailyCapSats,
    required this.poolApyBps,
    required this.poolTvlSats,
  });

  final bool deployed;
  final String vaultAddress;
  final String poolAddress;
  final bool paused;
  final int autoExecuteLimitSats;
  final int perTxLimitSats;
  final int dailyCapSats;
  final int cooldownSeconds;
  final int vaultBalanceSats;
  final int dailySpentSats;
  final int remainingDailyCapSats;
  final int poolApyBps;
  final int poolTvlSats;

  double get dailyUsageRatio {
    if (dailyCapSats <= 0) return 0;
    return (dailySpentSats / dailyCapSats).clamp(0.0, 1.0);
  }

  VaultPolicy copyWith({
    bool? deployed,
    String? vaultAddress,
    String? poolAddress,
    bool? paused,
    int? autoExecuteLimitSats,
    int? perTxLimitSats,
    int? dailyCapSats,
    int? cooldownSeconds,
    int? vaultBalanceSats,
    int? dailySpentSats,
    int? remainingDailyCapSats,
    int? poolApyBps,
    int? poolTvlSats,
  }) {
    return VaultPolicy(
      deployed: deployed ?? this.deployed,
      vaultAddress: vaultAddress ?? this.vaultAddress,
      poolAddress: poolAddress ?? this.poolAddress,
      paused: paused ?? this.paused,
      autoExecuteLimitSats: autoExecuteLimitSats ?? this.autoExecuteLimitSats,
      perTxLimitSats: perTxLimitSats ?? this.perTxLimitSats,
      dailyCapSats: dailyCapSats ?? this.dailyCapSats,
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      vaultBalanceSats: vaultBalanceSats ?? this.vaultBalanceSats,
      dailySpentSats: dailySpentSats ?? this.dailySpentSats,
      remainingDailyCapSats: remainingDailyCapSats ?? this.remainingDailyCapSats,
      poolApyBps: poolApyBps ?? this.poolApyBps,
      poolTvlSats: poolTvlSats ?? this.poolTvlSats,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VaultPolicy &&
          deployed == other.deployed &&
          vaultAddress == other.vaultAddress &&
          poolAddress == other.poolAddress &&
          paused == other.paused &&
          autoExecuteLimitSats == other.autoExecuteLimitSats &&
          perTxLimitSats == other.perTxLimitSats &&
          dailyCapSats == other.dailyCapSats &&
          cooldownSeconds == other.cooldownSeconds &&
          vaultBalanceSats == other.vaultBalanceSats &&
          dailySpentSats == other.dailySpentSats &&
          remainingDailyCapSats == other.remainingDailyCapSats &&
          poolApyBps == other.poolApyBps &&
          poolTvlSats == other.poolTvlSats;

  @override
  int get hashCode => Object.hash(
        deployed,
        vaultAddress,
        poolAddress,
        paused,
        autoExecuteLimitSats,
        perTxLimitSats,
        dailyCapSats,
        cooldownSeconds,
        vaultBalanceSats,
        dailySpentSats,
        remainingDailyCapSats,
        poolApyBps,
        poolTvlSats,
      );
}

/// Result of a pre-flight dry-run simulation against GuardedVault.
@immutable
class DryRunSimulation {
  const DryRunSimulation({
    required this.allowed,
    required this.needsEscalation,
    required this.guardCode,
    required this.reason,
  });

  final bool allowed;
  final bool needsEscalation;
  final int guardCode;
  final String reason;
}
