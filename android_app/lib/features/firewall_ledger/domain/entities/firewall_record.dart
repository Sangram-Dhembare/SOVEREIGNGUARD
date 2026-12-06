import 'package:flutter/foundation.dart';

enum FirewallOutcome { allowed, escalated, blocked }

enum LedgerFilter { all, allowed, escalated, blocked }

@immutable
class FirewallRecord {
  const FirewallRecord({
    required this.id,
    required this.timestamp,
    required this.goal,
    required this.isRedTeam,
    required this.target,
    required this.amountSats,
    required this.outcome,
    required this.guardCode,
    required this.reason,
    required this.decisionHash,
    required this.canonicalPayload,
    this.txHash,
    this.explorerUrl,
  });

  final String id;
  final String timestamp;
  final String goal;
  final bool isRedTeam;
  final String target;
  final String amountSats;
  final FirewallOutcome outcome;
  final int guardCode;
  final String reason;
  final String decisionHash;
  final Map<String, Object?> canonicalPayload;
  final String? txHash;
  final String? explorerUrl;
}
