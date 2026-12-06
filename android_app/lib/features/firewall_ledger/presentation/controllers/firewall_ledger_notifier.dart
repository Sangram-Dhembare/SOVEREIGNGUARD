import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/providers.dart';
import '../../../../core/error/result.dart';
import '../../data/repositories/ledger_repository_impl.dart';
import '../../domain/entities/firewall_record.dart';
import '../../domain/repositories/ledger_repository.dart';

@immutable
class FirewallLedgerState {
  const FirewallLedgerState({
    required this.records,
    this.filter = LedgerFilter.all,
  });

  final List<FirewallRecord> records;
  final LedgerFilter filter;

  List<FirewallRecord> get filteredRecords {
    return switch (filter) {
      LedgerFilter.all => records,
      LedgerFilter.allowed =>
        records.where((r) => r.outcome == FirewallOutcome.allowed).toList(),
      LedgerFilter.escalated =>
        records.where((r) => r.outcome == FirewallOutcome.escalated).toList(),
      LedgerFilter.blocked =>
        records.where((r) => r.outcome == FirewallOutcome.blocked).toList(),
    };
  }

  FirewallLedgerState copyWith({
    List<FirewallRecord>? records,
    LedgerFilter? filter,
  }) {
    return FirewallLedgerState(
      records: records ?? this.records,
      filter: filter ?? this.filter,
    );
  }
}

final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  return LedgerRepositoryImpl(bridgeApi: ref.watch(bridgeApiClientProvider));
});

final firewallLedgerProvider =
    AsyncNotifierProvider<FirewallLedgerNotifier, FirewallLedgerState>(
  FirewallLedgerNotifier.new,
);

class FirewallLedgerNotifier extends AsyncNotifier<FirewallLedgerState> {
  @override
  Future<FirewallLedgerState> build() async {
    final res = await ref.watch(ledgerRepositoryProvider).fetchLedger();
    return switch (res) {
      Success(value: final items) => FirewallLedgerState(records: items),
      Err(error: final failure) => throw failure,
    };
  }

  Future<void> refresh() async {
    final currentFilter = state.value?.filter ?? LedgerFilter.all;
    final res = await ref.read(ledgerRepositoryProvider).fetchLedger();
    state = switch (res) {
      Success(value: final items) => AsyncData(
          FirewallLedgerState(records: items, filter: currentFilter),
        ),
      Err(error: final failure) => AsyncError(failure, StackTrace.current),
    };
  }

  void setFilter(LedgerFilter filter) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(filter: filter));
  }
}
