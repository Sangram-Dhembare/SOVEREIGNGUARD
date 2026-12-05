import 'package:flutter/foundation.dart';

import '../../domain/entities/agent_event.dart';

@immutable
class AgentTerminalState {
  const AgentTerminalState({
    this.isRunning = false,
    this.isResolvingEscalation = false,
    this.events = const <AgentEvent>[],
    this.pendingEscalation,
    this.lastSummary,
    this.errorMessage,
  });

  final bool isRunning;
  final bool isResolvingEscalation;
  final List<AgentEvent> events;
  final EscalationRequest? pendingEscalation;
  final String? lastSummary;
  final String? errorMessage;

  AgentTerminalState copyWith({
    bool? isRunning,
    bool? isResolvingEscalation,
    List<AgentEvent>? events,
    EscalationRequest? pendingEscalation,
    bool clearEscalation = false,
    String? lastSummary,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AgentTerminalState(
      isRunning: isRunning ?? this.isRunning,
      isResolvingEscalation:
          isResolvingEscalation ?? this.isResolvingEscalation,
      events: events ?? this.events,
      pendingEscalation: clearEscalation
          ? null
          : (pendingEscalation ?? this.pendingEscalation),
      lastSummary: lastSummary ?? this.lastSummary,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
