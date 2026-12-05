import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/providers.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../data/repositories/vault_repository_impl.dart';
import '../../domain/entities/policy_preset.dart';
import '../../domain/repositories/vault_repository.dart';
import '../state/vault_guardrails_state.dart';

final vaultRepositoryProvider = Provider<VaultRepository>((ref) {
  return VaultRepositoryImpl(bridgeApi: ref.watch(bridgeApiClientProvider));
});

final vaultGuardrailsProvider =
    AsyncNotifierProvider<VaultGuardrailsNotifier, VaultGuardrailsState>(
  VaultGuardrailsNotifier.new,
);

class VaultGuardrailsNotifier extends AsyncNotifier<VaultGuardrailsState> {
  bool _attemptedAutoDetect = false;

  @override
  Future<VaultGuardrailsState> build() async {
    final repo = ref.watch(vaultRepositoryProvider);
    final res = await repo.getVaultPolicy();
    switch (res) {
      case Success(value: final policy):
        return VaultGuardrailsState(
          onChainPolicy: policy,
          draftPolicy: policy,
        );
      case Err(error: final failure):
        if (!_attemptedAutoDetect &&
            failure is NetworkFailure &&
            failure.code == null) {
          _attemptedAutoDetect = true;
          final found = await ref
              .read(bridgeEndpointProvider.notifier)
              .autoDetect(excludeCurrent: true);
          if (!ref.mounted) {
            throw failure;
          }
          if (found != null) {
            final retry = await ref.read(vaultRepositoryProvider).getVaultPolicy();
            if (!ref.mounted) {
              throw failure;
            }
            if (retry case Success(value: final policy)) {
              return VaultGuardrailsState(
                onChainPolicy: policy,
                draftPolicy: policy,
              );
            }
          }
        }
        throw failure;
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }

  void applyPreset(PolicyPreset preset) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        draftPolicy: current.draftPolicy.copyWith(
          autoExecuteLimitSats: preset.autoExecuteLimitSats,
          perTxLimitSats: preset.perTxLimitSats,
          dailyCapSats: preset.dailyCapSats,
          cooldownSeconds: preset.cooldownSeconds,
        ),
        clearError: true,
        clearDryRun: true,
      ),
    );
  }

  void updateDraftLimits({
    int? autoExecuteLimitSats,
    int? perTxLimitSats,
    int? dailyCapSats,
    int? cooldownSeconds,
  }) {
    final current = state.value;
    if (current == null) return;
    var nextAuto = autoExecuteLimitSats ?? current.draftPolicy.autoExecuteLimitSats;
    var nextPerTx = perTxLimitSats ?? current.draftPolicy.perTxLimitSats;
    var nextDaily = dailyCapSats ?? current.draftPolicy.dailyCapSats;

    if (nextPerTx < nextAuto) nextPerTx = nextAuto;
    if (nextDaily < nextPerTx) nextDaily = nextPerTx;

    state = AsyncData(
      current.copyWith(
        draftPolicy: current.draftPolicy.copyWith(
          autoExecuteLimitSats: nextAuto,
          perTxLimitSats: nextPerTx,
          dailyCapSats: nextDaily,
          cooldownSeconds: cooldownSeconds,
        ),
        clearError: true,
        clearDryRun: true,
      ),
    );
  }

  Future<void> savePolicyToSignet() async {
    final current = state.value;
    if (current == null || current.isSubmitting) return;

    state = AsyncData(
      current.copyWith(isSubmitting: true, clearError: true, clearFeedback: true),
    );

    final repo = ref.read(vaultRepositoryProvider);
    final draft = current.draftPolicy;
    final res = await repo.updateVaultPolicy(
      autoExecuteLimitSats: draft.autoExecuteLimitSats,
      perTxLimitSats: draft.perTxLimitSats,
      dailyCapSats: draft.dailyCapSats,
      cooldownSeconds: draft.cooldownSeconds,
    );

    switch (res) {
      case Success(value: final txHash):
        final refreshed = await repo.getVaultPolicy();
        final latestPolicy = refreshed.valueOrNull ?? draft;
        state = AsyncData(
          current.copyWith(
            onChainPolicy: latestPolicy,
            draftPolicy: latestPolicy,
            isSubmitting: false,
            lastTxHash: txHash,
            feedbackMessage: 'Policy updated on Tachi Signet',
          ),
        );
      case Err(error: final failure):
        // Preserve onChainPolicy cleanly on failure
        state = AsyncData(
          current.copyWith(
            isSubmitting: false,
            errorMessage: failure.message,
          ),
        );
    }
  }

  Future<void> togglePause(bool paused) async {
    final current = state.value;
    if (current == null || current.isSubmitting) return;

    state = AsyncData(
      current.copyWith(isSubmitting: true, clearError: true, clearFeedback: true),
    );

    final repo = ref.read(vaultRepositoryProvider);
    final res = await repo.setPaused(paused: paused);

    switch (res) {
      case Success(value: final txHash):
        final updated = current.onChainPolicy.copyWith(paused: paused);
        state = AsyncData(
          current.copyWith(
            onChainPolicy: updated,
            draftPolicy: current.draftPolicy.copyWith(paused: paused),
            isSubmitting: false,
            lastTxHash: txHash,
            feedbackMessage: paused ? 'Agent FROZEN on-chain' : 'Agent RESUMED on-chain',
          ),
        );
      case Err(error: final failure):
        state = AsyncData(
          current.copyWith(
            isSubmitting: false,
            errorMessage: failure.message,
          ),
        );
    }
  }

  Future<void> runDryRunSimulation(int amountSats) async {
    final current = state.value;
    if (current == null || current.isSimulating) return;

    state = AsyncData(current.copyWith(isSimulating: true, clearError: true));
    final repo = ref.read(vaultRepositoryProvider);
    final res = await repo.simulateAction(
      target: current.onChainPolicy.poolAddress,
      amountSats: amountSats,
    );

    switch (res) {
      case Success(value: final sim):
        state = AsyncData(
          current.copyWith(isSimulating: false, dryRunResult: sim),
        );
      case Err(error: final failure):
        state = AsyncData(
          current.copyWith(isSimulating: false, errorMessage: failure.message),
        );
    }
  }
}
