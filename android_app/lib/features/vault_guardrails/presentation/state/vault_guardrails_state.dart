import 'package:flutter/foundation.dart';

import '../../domain/entities/vault_policy.dart';

@immutable
class VaultGuardrailsState {
  const VaultGuardrailsState({
    required this.onChainPolicy,
    required this.draftPolicy,
    this.isSubmitting = false,
    this.isSimulating = false,
    this.dryRunResult,
    this.lastTxHash,
    this.feedbackMessage,
    this.errorMessage,
  });

  final VaultPolicy onChainPolicy;
  final VaultPolicy draftPolicy;
  final bool isSubmitting;
  final bool isSimulating;
  final DryRunSimulation? dryRunResult;
  final String? lastTxHash;
  final String? feedbackMessage;
  final String? errorMessage;

  bool get hasUnsavedChanges =>
      onChainPolicy.autoExecuteLimitSats != draftPolicy.autoExecuteLimitSats ||
      onChainPolicy.perTxLimitSats != draftPolicy.perTxLimitSats ||
      onChainPolicy.dailyCapSats != draftPolicy.dailyCapSats ||
      onChainPolicy.cooldownSeconds != draftPolicy.cooldownSeconds;

  VaultGuardrailsState copyWith({
    VaultPolicy? onChainPolicy,
    VaultPolicy? draftPolicy,
    bool? isSubmitting,
    bool? isSimulating,
    DryRunSimulation? dryRunResult,
    bool clearDryRun = false,
    String? lastTxHash,
    String? feedbackMessage,
    bool clearFeedback = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VaultGuardrailsState(
      onChainPolicy: onChainPolicy ?? this.onChainPolicy,
      draftPolicy: draftPolicy ?? this.draftPolicy,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isSimulating: isSimulating ?? this.isSimulating,
      dryRunResult: clearDryRun ? null : (dryRunResult ?? this.dryRunResult),
      lastTxHash: lastTxHash ?? this.lastTxHash,
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
