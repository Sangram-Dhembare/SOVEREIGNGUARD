import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/tachi_theme.dart';
import '../../../../core/widgets/tactile_press.dart';
import '../../domain/entities/agent_event.dart';
import '../controllers/agent_terminal_notifier.dart';

/// Tachi-styled Gemini + MCP Terminal with Red-Team Security Lab and Tier-2 Co-Sign cards.
class AgentTerminalScreen extends ConsumerStatefulWidget {
  const AgentTerminalScreen({super.key});

  @override
  ConsumerState<AgentTerminalScreen> createState() =>
      _AgentTerminalScreenState();
}

class _AgentTerminalScreenState extends ConsumerState<AgentTerminalScreen> {
  final _goalController = TextEditingController(
    text: 'Deposit 12000 sats into MockSignetYieldPool to earn Signet yield.',
  );

  @override
  void dispose() {
    _goalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(agentTerminalProvider);
    final notifier = ref.read(agentTerminalProvider.notifier);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Container(
          decoration: BoxDecoration(
            color: TachiColors.bgCard,
            border: Border.all(color: TachiColors.borderSubtle),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Gemini + Tachi MCP Mandate',
                style: TachiTheme.body(
                  const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: TachiColors.text,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _goalController,
                minLines: 2,
                maxLines: 3,
                style: TachiTheme.mono(const TextStyle(fontSize: 12.5)),
                decoration: const InputDecoration(
                  hintText: 'Instruct your Bitcoin DeFi agent...',
                ),
              ),
              const SizedBox(height: 10),
              TactilePress(
                enabled: !state.isRunning,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: state.isRunning
                        ? null
                        : () => notifier.runGoal(_goalController.text),
                    icon: state.isRunning
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.play_arrow),
                    label: Text(
                      state.isRunning
                          ? 'Gemini Reasoning & Signing...'
                          : 'Execute Agent Goal',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: TachiColors.tintRed,
            border: Border.all(color: TachiColors.borderRed),
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.security,
                    size: 16,
                    color: TachiColors.redSoft,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Red-Team Security Lab',
                      style: TachiTheme.body(
                        const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: TachiColors.redSoft,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final scenario in RedTeamScenario.values)
                    TactilePress(
                      enabled: !state.isRunning,
                      child: ActionChip(
                        backgroundColor: TachiColors.bgField,
                        side: const BorderSide(color: TachiColors.borderRed),
                        avatar: const Icon(
                          Icons.bolt,
                          size: 15,
                          color: TachiColors.err,
                        ),
                        label: Text(scenario.label),
                        onPressed: state.isRunning
                            ? null
                            : () => notifier.triggerRedTeam(scenario),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (state.pendingEscalation != null) ...[
          const SizedBox(height: 12),
          _EscalationCard(
            request: state.pendingEscalation!,
            isResolving: state.isResolvingEscalation,
            onApprove: () => notifier.resolveEscalation(approve: true),
            onReject: () => notifier.resolveEscalation(approve: false),
          ),
        ],
        if (state.errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: TachiColors.tintRed,
              border: Border.all(color: TachiColors.borderRed),
              borderRadius: BorderRadius.circular(2),
            ),
            child: ListTile(
              leading: const Icon(Icons.error_outline, color: TachiColors.err),
              title: Text(
                state.errorMessage!,
                style: const TextStyle(color: TachiColors.err),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'LIVE EXECUTION TRACE (${state.events.length})',
          style: TachiTheme.display(
            const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: TachiColors.textMuted,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (state.events.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Awaiting agent execution. Submit a mandate or run a Red-Team attack above.',
                style: TachiTheme.mono(
                  const TextStyle(fontSize: 12, color: TachiColors.textMuted),
                ),
              ),
            ),
          )
        else
          for (final ev in state.events) _EventTile(event: ev),
      ],
    );
  }
}

class _EscalationCard extends StatelessWidget {
  const _EscalationCard({
    required this.request,
    required this.isResolving,
    required this.onApprove,
    required this.onReject,
  });

  final EscalationRequest request;
  final bool isResolving;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF231604),
        border: Border.all(color: TachiColors.warn),
        borderRadius: BorderRadius.circular(2),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: TachiColors.warn),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Human Co-Sign Required (Proposal #${request.proposalId})',
                  style: TachiTheme.display(
                    const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: TachiColors.warn,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Amount: ${request.amountSats} sats • Target: ${request.target}',
            style: TachiTheme.mono(
              const TextStyle(fontSize: 11.5, color: Colors.white),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isResolving ? null : onReject,
                  child: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: isResolving ? null : onApprove,
                  child: const Text('Approve & Execute'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});

  final AgentEvent event;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (event.type) {
      AgentEventType.mcpQuery => (Icons.hub_outlined, TachiColors.textMuted),
      AgentEventType.geminiThought => (Icons.psychology_outlined, Colors.white),
      AgentEventType.dryRun => (Icons.science_outlined, TachiColors.warn),
      AgentEventType.txAllowed => (Icons.check_circle, TachiColors.ok),
      AgentEventType.txEscalated => (Icons.pending_actions, TachiColors.warn),
      AgentEventType.txBlocked => (Icons.gpp_bad, TachiColors.err),
      AgentEventType.agentDone => (Icons.done_all, TachiColors.ok),
      AgentEventType.agentError => (Icons.error_outline, TachiColors.err),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: TachiColors.bgCard,
        border: Border.all(color: TachiColors.borderSubtle),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(
          event.title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
        ),
        subtitle: Text(
          event.detail,
          style: TachiTheme.mono(
            const TextStyle(fontSize: 11.5, color: TachiColors.textMuted),
          ),
        ),
      ),
    );
  }
}
