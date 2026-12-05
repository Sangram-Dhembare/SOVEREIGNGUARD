import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/network/bridge_api_client.dart';
import '../../domain/entities/vault_policy.dart';
import '../../domain/repositories/vault_repository.dart';
import '../models/vault_policy_dto.dart';

class VaultRepositoryImpl implements VaultRepository {
  const VaultRepositoryImpl({required this._bridgeApi});

  final BridgeApiClient _bridgeApi;

  @override
  Future<Result<VaultPolicy, Failure>> getVaultPolicy() async {
    final res = await _bridgeApi.getJson('/policy');
    return res.map(VaultPolicyDto.fromJson);
  }

  @override
  Future<Result<String, Failure>> updateVaultPolicy({
    required int autoExecuteLimitSats,
    required int perTxLimitSats,
    required int dailyCapSats,
    required int cooldownSeconds,
  }) async {
    if (autoExecuteLimitSats <= 0 ||
        perTxLimitSats < autoExecuteLimitSats ||
        dailyCapSats < perTxLimitSats) {
      return const Err(
        ValidationFailure(
          'Ensure 0 < Auto Limit <= Per-Tx Limit <= Daily Cap.',
        ),
      );
    }

    final res = await _bridgeApi.postJson(
      '/policy',
      body: <String, dynamic>{
        'autoExecuteLimit': autoExecuteLimitSats,
        'perTxLimit': perTxLimitSats,
        'dailyCap': dailyCapSats,
        'cooldownSeconds': cooldownSeconds,
      },
    );
    return res.map((json) => (json['txHash'] as String?) ?? '');
  }

  @override
  Future<Result<String, Failure>> setPaused({required bool paused}) async {
    final res = await _bridgeApi.postJson(
      '/pause',
      body: <String, dynamic>{'paused': paused},
    );
    return res.map((json) => (json['txHash'] as String?) ?? '');
  }

  @override
  Future<Result<DryRunSimulation, Failure>> simulateAction({
    required String target,
    required int amountSats,
  }) async {
    final res = await _bridgeApi.postJson(
      '/simulate',
      body: <String, dynamic>{
        'target': target,
        'amountSats': amountSats,
      },
    );
    return res.map(VaultPolicyDto.simulationFromJson);
  }
}
