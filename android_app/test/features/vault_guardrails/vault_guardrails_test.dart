import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/app/di/providers.dart';
import 'package:sovereign_guard/core/error/failure.dart';
import 'package:sovereign_guard/core/error/result.dart';
import 'package:sovereign_guard/features/vault_guardrails/data/models/vault_policy_dto.dart';
import 'package:sovereign_guard/features/vault_guardrails/domain/entities/policy_preset.dart';
import 'package:sovereign_guard/features/vault_guardrails/domain/entities/vault_policy.dart';
import 'package:sovereign_guard/features/vault_guardrails/domain/repositories/vault_repository.dart';
import 'package:sovereign_guard/features/vault_guardrails/presentation/controllers/vault_guardrails_notifier.dart';
import 'package:sovereign_guard/features/vault_guardrails/presentation/screens/vault_guardrails_screen.dart';

class _FakeVaultRepository implements VaultRepository {
  VaultPolicy current = const VaultPolicy(
    deployed: true,
    vaultAddress: '0x1111',
    poolAddress: '0x2222',
    paused: false,
    autoExecuteLimitSats: 20000,
    perTxLimitSats: 50000,
    dailyCapSats: 100000,
    cooldownSeconds: 30,
    vaultBalanceSats: 500000,
    dailySpentSats: 15000,
    remainingDailyCapSats: 85000,
    poolApyBps: 650,
    poolTvlSats: 15000,
  );

  bool failNextUpdate = false;

  @override
  Future<Result<VaultPolicy, Failure>> getVaultPolicy() async => Success(current);

  @override
  Future<Result<String, Failure>> updateVaultPolicy({
    required int autoExecuteLimitSats,
    required int perTxLimitSats,
    required int dailyCapSats,
    required int cooldownSeconds,
  }) async {
    if (failNextUpdate) {
      return const Err(RpcFailure('Signet mempool rejected'));
    }
    current = current.copyWith(
      autoExecuteLimitSats: autoExecuteLimitSats,
      perTxLimitSats: perTxLimitSats,
      dailyCapSats: dailyCapSats,
      cooldownSeconds: cooldownSeconds,
    );
    return const Success('0xabc123');
  }

  @override
  Future<Result<String, Failure>> setPaused({required bool paused}) async {
    current = current.copyWith(paused: paused);
    return const Success('0xpause123');
  }

  @override
  Future<Result<DryRunSimulation, Failure>> simulateAction({
    required String target,
    required int amountSats,
  }) async {
    if (amountSats <= current.autoExecuteLimitSats) {
      return const Success(
        DryRunSimulation(
          allowed: true,
          needsEscalation: false,
          guardCode: 0,
          reason: 'ALLOWED',
        ),
      );
    }
    return const Success(
      DryRunSimulation(
        allowed: false,
        needsEscalation: false,
        guardCode: 6,
        reason: 'EXCEEDS_PER_TX_LIMIT',
      ),
    );
  }
}

void main() {
  test('VaultPolicyDto parses Signet bridge JSON cleanly', () {
    final policy = VaultPolicyDto.fromJson({
      'deployed': true,
      'vaultAddress': '0xVAULT',
      'poolAddress': '0xPOOL',
      'paused': false,
      'autoExecuteLimit': '20000',
      'perTxLimit': '50000',
      'dailyCap': '100000',
      'cooldownSeconds': '30',
      'vaultBalanceSats': '500000',
      'dailySpent': '10000',
      'remainingDailyCap': '90000',
      'poolApyBps': '650',
      'poolTvlSats': '10000',
    });

    expect(policy.deployed, isTrue);
    expect(policy.autoExecuteLimitSats, 20000);
    expect(policy.dailyUsageRatio, 0.1);
  });

  test('VaultGuardrailsNotifier preserves onChainPolicy if save fails & updates pause', () async {
    final fakeRepo = _FakeVaultRepository();
    final container = ProviderContainer.test(
      overrides: [vaultRepositoryProvider.overrideWithValue(fakeRepo)],
    );

    final initial = await container.read(vaultGuardrailsProvider.future);
    expect(initial.onChainPolicy.autoExecuteLimitSats, 20000);

    final notifier = container.read(vaultGuardrailsProvider.notifier);
    notifier.applyPreset(PolicyPreset.presets.first); // Conservative: 10k auto

    final afterPreset = container.read(vaultGuardrailsProvider).value!;
    expect(afterPreset.draftPolicy.autoExecuteLimitSats, 10000);
    expect(afterPreset.onChainPolicy.autoExecuteLimitSats, 20000);
    expect(afterPreset.hasUnsavedChanges, isTrue);

    fakeRepo.failNextUpdate = true;
    await notifier.savePolicyToSignet();
    final afterFail = container.read(vaultGuardrailsProvider).value!;
    expect(afterFail.onChainPolicy.autoExecuteLimitSats, 20000);
    expect(afterFail.errorMessage, contains('Signet mempool rejected'));

    await notifier.togglePause(true);
    final afterPause = container.read(vaultGuardrailsProvider).value!;
    expect(afterPause.onChainPolicy.paused, isTrue);
    expect(afterPause.feedbackMessage, contains('FROZEN'));
  });

  testWidgets('VaultGuardrailsScreen renders sliders, presets, and dry-run simulator cleanly', (
    tester,
  ) async {
    final fakeRepo = _FakeVaultRepository();
    await tester.binding.setSurfaceSize(const Size(390, 844));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultRepositoryProvider.overrideWithValue(fakeRepo)],
        child: const MaterialApp(
          home: Scaffold(body: VaultGuardrailsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('500000 sats'), findsOneWidget);
    expect(find.text('Conservative DCA'), findsOneWidget);
    expect(find.text('On-Chain Guardrail Rules'), findsOneWidget);
    expect(find.text('3-Tier Autonomy'), findsOneWidget);
    expect(find.text('Human Co-Sign'), findsNothing);

    await tester.tap(find.text('3-Tier Autonomy'));
    await tester.pumpAndSettle();
    expect(find.text('Human Co-Sign'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -480));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dry Run'));
    await tester.pumpAndSettle();
    expect(find.text('Policy Check: ALLOWED'), findsOneWidget);
  });

  test('Auto-detects working bridge endpoint on NetworkFailure(code: null)', () async {
    final fakeRepo = _FakeVaultRepository();
    var attempts = 0;

    final container = ProviderContainer.test(
      overrides: [
        bridgeProbeProvider.overrideWithValue((candidates) async {
          return 'http://127.0.0.1:8080';
        }),
        vaultRepositoryProvider.overrideWith((ref) {
          final endpoint = ref.watch(bridgeEndpointProvider);
          return _EndpointAwareFakeRepo(
            delegate: fakeRepo,
            succeedOnlyAt: 'http://127.0.0.1:8080',
            currentEndpoint: endpoint,
            onCall: () => attempts++,
          );
        }),
      ],
    );

    final sub = container.listen(vaultGuardrailsProvider, (_, _) {});
    addTearDown(sub.close);

    for (var i = 0; i < 20; i++) {
      if (container.read(vaultGuardrailsProvider).hasValue) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    final state = container.read(vaultGuardrailsProvider).requireValue;
    expect(state.onChainPolicy.vaultAddress, '0x1111');
    expect(container.read(bridgeEndpointProvider), 'http://127.0.0.1:8080');
    expect(attempts, greaterThanOrEqualTo(2));
  });
}

class _EndpointAwareFakeRepo implements VaultRepository {
  _EndpointAwareFakeRepo({
    required this.delegate,
    required this.succeedOnlyAt,
    required this.currentEndpoint,
    required this.onCall,
  });

  final _FakeVaultRepository delegate;
  final String succeedOnlyAt;
  final String currentEndpoint;
  final VoidCallback onCall;

  @override
  Future<Result<VaultPolicy, Failure>> getVaultPolicy() async {
    onCall();
    if (currentEndpoint != succeedOnlyAt) {
      return const Err(NetworkFailure('Cannot reach bridge'));
    }
    return delegate.getVaultPolicy();
  }

  @override
  Future<Result<String, Failure>> setPaused({required bool paused}) =>
      delegate.setPaused(paused: paused);

  @override
  Future<Result<DryRunSimulation, Failure>> simulateAction({
    required String target,
    required int amountSats,
  }) =>
      delegate.simulateAction(target: target, amountSats: amountSats);

  @override
  Future<Result<String, Failure>> updateVaultPolicy({
    required int autoExecuteLimitSats,
    required int perTxLimitSats,
    required int dailyCapSats,
    required int cooldownSeconds,
  }) =>
      delegate.updateVaultPolicy(
        autoExecuteLimitSats: autoExecuteLimitSats,
        perTxLimitSats: perTxLimitSats,
        dailyCapSats: dailyCapSats,
        cooldownSeconds: cooldownSeconds,
      );
}
