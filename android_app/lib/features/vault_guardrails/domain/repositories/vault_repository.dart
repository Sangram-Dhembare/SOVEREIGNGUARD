import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../entities/vault_policy.dart';

abstract interface class VaultRepository {
  Future<Result<VaultPolicy, Failure>> getVaultPolicy();

  Future<Result<String, Failure>> updateVaultPolicy({
    required int autoExecuteLimitSats,
    required int perTxLimitSats,
    required int dailyCapSats,
    required int cooldownSeconds,
  });

  Future<Result<String, Failure>> setPaused({required bool paused});

  Future<Result<DryRunSimulation, Failure>> simulateAction({
    required String target,
    required int amountSats,
  });
}
