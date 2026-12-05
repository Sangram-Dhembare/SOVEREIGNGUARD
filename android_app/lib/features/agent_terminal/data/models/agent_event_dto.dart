import '../../domain/entities/agent_event.dart';

class AgentEventDto {
  const AgentEventDto._();

  static AgentEvent fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] as String?) ?? 'GEMINI_THOUGHT';
    final data = (json['data'] as Map<String, dynamic>?) ?? const {};

    EscalationRequest? escalation;
    if (rawType == 'TX_ESCALATED' && data['proposalId'] != null) {
      escalation = EscalationRequest(
        proposalId: '${data['proposalId']}',
        target: (data['target'] as String?) ?? '',
        amountSats: '${data['amountSats'] ?? '0'}',
        calldataHex: (data['calldataHex'] as String?) ?? '0x',
        decisionHash: (data['decisionHash'] as String?) ?? '',
        txHash: data['txHash'] as String?,
      );
    }

    return AgentEvent(
      id: (json['id'] as String?) ?? '${DateTime.now().microsecondsSinceEpoch}',
      timestamp: (json['timestamp'] as String?) ?? '',
      type: _parseType(rawType),
      title: (json['title'] as String?) ?? '',
      detail: (json['detail'] as String?) ?? '',
      txHash: data['txHash'] as String?,
      explorerUrl: data['explorerUrl'] as String?,
      escalation: escalation,
    );
  }

  static AgentEventType _parseType(String raw) {
    return switch (raw) {
      'MCP_QUERY' => AgentEventType.mcpQuery,
      'GEMINI_THOUGHT' => AgentEventType.geminiThought,
      'DRY_RUN' => AgentEventType.dryRun,
      'TX_ALLOWED' => AgentEventType.txAllowed,
      'TX_ESCALATED' => AgentEventType.txEscalated,
      'TX_BLOCKED' => AgentEventType.txBlocked,
      'AGENT_DONE' => AgentEventType.agentDone,
      'AGENT_ERROR' => AgentEventType.agentError,
      _ => AgentEventType.geminiThought,
    };
  }
}
