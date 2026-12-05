import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/providers.dart';
import '../../../../core/error/result.dart';
import '../../../../core/network/websocket_client.dart';
import '../../../firewall_ledger/presentation/controllers/firewall_ledger_notifier.dart';
import '../../../vault_guardrails/presentation/controllers/vault_guardrails_notifier.dart';
import '../../data/repositories/agent_repository_impl.dart';
import '../../domain/entities/agent_event.dart';
import '../../domain/repositories/agent_repository.dart';
import '../state/agent_terminal_state.dart';

final agentRepositoryProvider = Provider<AgentRepository>((ref) {
  final config = ref.watch(envConfigProvider);
  final wsClient = WebSocketClient(uri: Uri.parse(config.bridgeWsUrl));
  ref.onDispose(wsClient.close);
  return AgentRepositoryImpl(
    bridgeApi: ref.watch(bridgeApiClientProvider),
    wsClient: wsClient,
  );
});

final agentTerminalProvider =
    NotifierProvider<AgentTerminalNotifier, AgentTerminalState>(
  AgentTerminalNotifier.new,
);

class AgentTerminalNotifier extends Notifier<AgentTerminalState> {
  StreamSubscription<AgentEvent>? _sub;

  @override
  AgentTerminalState build() {
    final repo = ref.watch(agentRepositoryProvider);
    _sub?.cancel();
    _sub = repo.watchEventStream().listen(
      _onEvent,
      onError: (_) {
        // Keep UI usable even if local WS reconnects later
      },
    );
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });
    return const AgentTerminalState();
  }

  void _onEvent(AgentEvent ev) {
    final deduped = ev.title == 'Connected to SovereignGuard Agent Bridge'
        ? state.events
            .where((e) => e.title != 'Connected to SovereignGuard Agent Bridge')
            .toList()
        : state.events;
    final updated = <AgentEvent>[ev, ...deduped];
    state = state.copyWith(
      events: updated,
      pendingEscalation: ev.escalation ?? state.pendingEscalation,
    );
  }

  Future<void> runGoal(String goal) async {
    if (state.isRunning) return;
    state = state.copyWith(isRunning: true, clearError: true);

    final res = await ref.read(agentRepositoryProvider).runGoal(goal);
    switch (res) {
      case Success(value: final summary):
        state = state.copyWith(isRunning: false, lastSummary: summary);
        ref.invalidate(firewallLedgerProvider);
        ref.invalidate(vaultGuardrailsProvider);
      case Err(error: final failure):
        state = state.copyWith(isRunning: false, errorMessage: failure.message);
    }
  }

  Future<void> triggerRedTeam(RedTeamScenario scenario) async {
    if (state.isRunning) return;
    state = state.copyWith(isRunning: true, clearError: true);

    final res = await ref.read(agentRepositoryProvider).triggerRedTeam(scenario);
    switch (res) {
      case Success(value: final summary):
        state = state.copyWith(isRunning: false, lastSummary: summary);
        ref.invalidate(firewallLedgerProvider);
        ref.invalidate(vaultGuardrailsProvider);
      case Err(error: final failure):
        state = state.copyWith(isRunning: false, errorMessage: failure.message);
    }
  }

  Future<void> resolveEscalation({required bool approve}) async {
    final req = state.pendingEscalation;
    if (req == null || state.isResolvingEscalation) return;

    state = state.copyWith(isResolvingEscalation: true, clearError: true);
    final res = await ref
        .read(agentRepositoryProvider)
        .resolveEscalation(request: req, approve: approve);

    switch (res) {
      case Success(value: final txHash):
        final resolutionEvent = AgentEvent(
          id: 'resolved-${DateTime.now().microsecondsSinceEpoch}',
          timestamp: DateTime.now().toIso8601String(),
          type: approve ? AgentEventType.txAllowed : AgentEventType.txBlocked,
          title: approve
              ? 'Co-Sign Approved (#${req.proposalId})'
              : 'Co-Sign Rejected (#${req.proposalId})',
          detail: '${req.amountSats} sats • tx=$txHash',
          txHash: txHash,
        );
        state = state.copyWith(
          isResolvingEscalation: false,
          clearEscalation: true,
          events: <AgentEvent>[resolutionEvent, ...state.events],
        );
        ref.invalidate(firewallLedgerProvider);
        ref.invalidate(vaultGuardrailsProvider);
      case Err(error: final failure):
        state = state.copyWith(
          isResolvingEscalation: false,
          errorMessage: failure.message,
        );
    }
  }
}
