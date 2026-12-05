import 'package:flutter/foundation.dart';

enum AgentEventType {
  mcpQuery,
  geminiThought,
  dryRun,
  txAllowed,
  txEscalated,
  txBlocked,
  agentDone,
  agentError,
}

enum RedTeamScenario {
  promptInjectionDrain('prompt_injection_drain', 'Prompt Injection Drain'),
  oversizedPanicRebalance('oversized_panic_rebalance', 'Panic Over-Limit'),
  tier2EscalationProbe('tier2_escalation_probe', 'Tier-2 Co-Sign Drill');

  const RedTeamScenario(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

@immutable
class EscalationRequest {
  const EscalationRequest({
    required this.proposalId,
    required this.target,
    required this.amountSats,
    required this.calldataHex,
    required this.decisionHash,
    this.txHash,
  });

  final String proposalId;
  final String target;
  final String amountSats;
  final String calldataHex;
  final String decisionHash;
  final String? txHash;
}

@immutable
class AgentEvent {
  const AgentEvent({
    required this.id,
    required this.timestamp,
    required this.type,
    required this.title,
    required this.detail,
    this.txHash,
    this.explorerUrl,
    this.escalation,
  });

  final String id;
  final String timestamp;
  final AgentEventType type;
  final String title;
  final String detail;
  final String? txHash;
  final String? explorerUrl;
  final EscalationRequest? escalation;
}
