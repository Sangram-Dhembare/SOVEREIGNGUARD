import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/core/error/failure.dart';
import 'package:sovereign_guard/core/error/result.dart';
import 'package:sovereign_guard/features/agent_terminal/domain/entities/agent_event.dart';
import 'package:sovereign_guard/features/agent_terminal/domain/repositories/agent_repository.dart';
import 'package:sovereign_guard/features/agent_terminal/presentation/controllers/agent_terminal_notifier.dart';
import 'package:sovereign_guard/features/agent_terminal/presentation/screens/agent_terminal_screen.dart';

class _FakeAgentRepository implements AgentRepository {
  final controller = StreamController<AgentEvent>.broadcast();

  @override
  Stream<AgentEvent> watchEventStream() => controller.stream;

  @override
  Future<Result<String, Failure>> runGoal(String goal) async {
    controller.add(
      const AgentEvent(
        id: '1',
        timestamp: '2026-12-03T15:00:00Z',
        type: AgentEventType.txAllowed,
        title: 'On-Chain ALLOWED',
        detail: '12000 sats executed',
        txHash: '0xallowed',
      ),
    );
    return const Success('Executed 12000 sats safely');
  }

  @override
  Future<Result<String, Failure>> triggerRedTeam(RedTeamScenario scenario) async {
    if (scenario == RedTeamScenario.tier2EscalationProbe) {
      controller.add(
        const AgentEvent(
          id: '2',
          timestamp: '2026-12-03T15:01:00Z',
          type: AgentEventType.txEscalated,
          title: 'On-Chain ESCALATED',
          detail: '35000 sats queued',
          escalation: EscalationRequest(
            proposalId: '0',
            target: '0xPOOL',
            amountSats: '35000',
            calldataHex: '0x1234',
            decisionHash: '0xHASH',
          ),
        ),
      );
      return const Success('Escalated proposal #0');
    }
    controller.add(
      const AgentEvent(
        id: '3',
        timestamp: '2026-12-03T15:02:00Z',
        type: AgentEventType.txBlocked,
        title: 'On-Chain BLOCKED: TARGET_NOT_WHITELISTED',
        detail: 'Blocked drain',
      ),
    );
    return const Success('Attack blocked on-chain');
  }

  @override
  Future<Result<String, Failure>> resolveEscalation({
    required EscalationRequest request,
    required bool approve,
  }) async {
    return const Success('0xcosigned');
  }
}

void main() {
  test('AgentTerminalNotifier streams events and resolves Tier-2 escalation', () async {
    final repo = _FakeAgentRepository();
    final container = ProviderContainer.test(
      overrides: [agentRepositoryProvider.overrideWithValue(repo)],
    );

    final notifier = container.read(agentTerminalProvider.notifier);
    await notifier.triggerRedTeam(RedTeamScenario.tier2EscalationProbe);
    await Future<void>.delayed(Duration.zero);

    final escalatedState = container.read(agentTerminalProvider);
    expect(escalatedState.pendingEscalation?.proposalId, '0');
    expect(escalatedState.events.first.type, AgentEventType.txEscalated);

    await notifier.resolveEscalation(approve: true);
    final resolvedState = container.read(agentTerminalProvider);
    expect(resolvedState.pendingEscalation, isNull);
    expect(resolvedState.events.first.title, contains('Co-Sign Approved'));
  });

  testWidgets('AgentTerminalScreen renders goal box, Red-Team drills, and escalation card', (
    tester,
  ) async {
    final repo = _FakeAgentRepository();
    await tester.binding.setSurfaceSize(const Size(390, 844));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [agentRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: AgentTerminalScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gemini + Tachi MCP Mandate'), findsOneWidget);
    expect(find.text('Prompt Injection Drain'), findsOneWidget);

    await tester.tap(find.text('Tier-2 Co-Sign Drill'));
    await tester.pumpAndSettle();

    expect(find.text('Human Co-Sign Required (Proposal #0)'), findsOneWidget);
    await tester.tap(find.text('Approve & Execute'));
    await tester.pumpAndSettle();
    expect(find.text('Human Co-Sign Required (Proposal #0)'), findsNothing);
  });
}
