import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/app/app.dart';
import 'package:sovereign_guard/app/di/providers.dart';
import 'package:sovereign_guard/core/error/failure.dart';
import 'package:sovereign_guard/core/error/result.dart';
import 'package:sovereign_guard/core/network/tachi_rpc_client.dart';
import 'package:sovereign_guard/features/agent_terminal/domain/entities/agent_event.dart';
import 'package:sovereign_guard/features/agent_terminal/domain/repositories/agent_repository.dart';
import 'package:sovereign_guard/features/agent_terminal/presentation/controllers/agent_terminal_notifier.dart';
import 'package:sovereign_guard/features/firewall_ledger/domain/entities/firewall_record.dart';
import 'package:sovereign_guard/features/firewall_ledger/domain/repositories/ledger_repository.dart';
import 'package:sovereign_guard/features/firewall_ledger/presentation/controllers/firewall_ledger_notifier.dart';
import 'package:sovereign_guard/features/vault_guardrails/domain/entities/vault_policy.dart';
import 'package:sovereign_guard/features/vault_guardrails/domain/repositories/vault_repository.dart';
import 'package:sovereign_guard/features/vault_guardrails/presentation/controllers/vault_guardrails_notifier.dart';

class _ShellVaultRepo implements VaultRepository {
  @override
  Future<Result<VaultPolicy, Failure>> getVaultPolicy() async => const Success(
        VaultPolicy(
          deployed: true,
          vaultAddress: '0xVAULT',
          poolAddress: '0xPOOL',
          paused: false,
          autoExecuteLimitSats: 20000,
          perTxLimitSats: 50000,
          dailyCapSats: 100000,
          cooldownSeconds: 30,
          vaultBalanceSats: 500000,
          dailySpentSats: 0,
          remainingDailyCapSats: 100000,
          poolApyBps: 650,
          poolTvlSats: 0,
        ),
      );

  @override
  Future<Result<String, Failure>> setPaused({required bool paused}) async =>
      const Success('0x1');

  @override
  Future<Result<DryRunSimulation, Failure>> simulateAction({
    required String target,
    required int amountSats,
  }) async =>
      const Success(
        DryRunSimulation(
          allowed: true,
          needsEscalation: false,
          guardCode: 0,
          reason: 'ALLOWED',
        ),
      );

  @override
  Future<Result<String, Failure>> updateVaultPolicy({
    required int autoExecuteLimitSats,
    required int perTxLimitSats,
    required int dailyCapSats,
    required int cooldownSeconds,
  }) async =>
      const Success('0x2');
}

class _ShellAgentRepo implements AgentRepository {
  final _ctrl = StreamController<AgentEvent>.broadcast();
  @override
  Future<Result<String, Failure>> resolveEscalation({
    required EscalationRequest request,
    required bool approve,
  }) async =>
      const Success('0x3');
  @override
  Future<Result<String, Failure>> runGoal(String goal) async =>
      const Success('ok');
  @override
  Future<Result<String, Failure>> triggerRedTeam(RedTeamScenario s) async =>
      const Success('blocked');
  @override
  Stream<AgentEvent> watchEventStream() => _ctrl.stream;
}

class _ShellLedgerRepo implements LedgerRepository {
  @override
  Future<Result<List<FirewallRecord>, Failure>> fetchLedger() async =>
      const Success(<FirewallRecord>[]);
}

void main() {
  testWidgets('SovereignGuardApp navigates across Vault, Agent, and Ledger tabs', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tachiStatusProvider.overrideWith(
            (ref) async => const TachiNodeStatus(
              network: 'tachi-signet-1',
              moniker: 'vm-node-testnet-1',
              latestBlockHeight: 99999,
              latestBlockHash: '0xBEEF',
              catchingUp: false,
            ),
          ),
          vaultRepositoryProvider.overrideWithValue(_ShellVaultRepo()),
          agentRepositoryProvider.overrideWithValue(_ShellAgentRepo()),
          ledgerRepositoryProvider.overrideWithValue(_ShellLedgerRepo()),
        ],
        child: const SovereignGuardApp(allowRuntimeFontFetching: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('On-Chain Guardrails\nfor Bitcoin Agents'), findsOneWidget);
    await tester.tap(find.text('Continue to Vault'));
    await tester.pumpAndSettle();

    expect(find.text('SovereignGuard'), findsOneWidget);
    expect(find.text('SATVM'), findsOneWidget);
    expect(find.text('On-Chain Guardrail Rules'), findsOneWidget);
    expect(find.text('3-Tier Autonomy'), findsOneWidget);

    // Pie breakdown stays collapsed until tapped
    expect(find.text('Human Co-Sign'), findsNothing);
    await tester.tap(find.text('3-Tier Autonomy'));
    await tester.pumpAndSettle();
    expect(find.text('Human Co-Sign'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.smart_toy_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Gemini + Tachi MCP Mandate'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();
    expect(find.text('ALL'), findsOneWidget);
  });
}
