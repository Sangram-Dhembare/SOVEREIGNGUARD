import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/providers.dart';
import '../../../../app/theme/tachi_theme.dart';
import '../../../../core/network/safe_url_launcher.dart';
import '../../../../core/widgets/signet_status_banner.dart';
import '../../../../core/widgets/tactile_press.dart';
import '../../../proof_inspector/presentation/widgets/proof_inspector_sheet.dart';
import '../../domain/entities/firewall_record.dart';
import '../controllers/firewall_ledger_notifier.dart';

/// Tachi-styled filterable ledger of Allowed, Escalated, and Blocked Signet transactions.
class FirewallLedgerScreen extends ConsumerWidget {
  const FirewallLedgerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(firewallLedgerProvider);
    final notifier = ref.read(firewallLedgerProvider.notifier);

    return asyncState.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: TachiColors.redBright),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                err.toString(),
                textAlign: TextAlign.center,
                style: TachiTheme.mono(
                  const TextStyle(fontSize: 12, color: TachiColors.err),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: notifier.refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('RETRY'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await ref
                          .read(bridgeEndpointProvider.notifier)
                          .autoDetect();
                      await notifier.refresh();
                    },
                    icon: const Icon(Icons.radar, size: 18),
                    label: const Text('AUTO-DETECT'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        SignetStatusBanner.showBridgeSheet(context, ref),
                    icon: const Icon(Icons.lan_outlined, size: 18),
                    label: const Text('ENDPOINT'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      data: (state) {
        final items = state.filteredRecords;
        final allowedCount = state.records
            .where((r) => r.outcome == FirewallOutcome.allowed)
            .length;
        final escalatedCount = state.records
            .where((r) => r.outcome == FirewallOutcome.escalated)
            .length;
        final blockedCount = state.records
            .where((r) => r.outcome == FirewallOutcome.blocked)
            .length;

        return RefreshIndicator(
          color: TachiColors.redBright,
          backgroundColor: TachiColors.bgCard,
          onRefresh: notifier.refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _LedgerStatsStrip(
                allowed: allowedCount,
                escalated: escalatedCount,
                blocked: blockedCount,
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in LedgerFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(f.name.toUpperCase()),
                          selected: state.filter == f,
                          onSelected: (_) => notifier.setFilter(f),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'No transactions recorded yet. Run an Agent Goal or Red-Team drill in the Agent tab, then pull down to refresh.',
                      style: TachiTheme.mono(
                        const TextStyle(fontSize: 12, color: TachiColors.textMuted),
                      ),
                    ),
                  ),
                )
              else
                for (final rec in items) _FirewallRecordCard(record: rec),
            ],
          ),
        );
      },
    );
  }
}

class _LedgerStatsStrip extends StatelessWidget {
  const _LedgerStatsStrip({
    required this.allowed,
    required this.escalated,
    required this.blocked,
  });

  final int allowed;
  final int escalated;
  final int blocked;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatBox(
            label: 'ALLOWED',
            value: '$allowed',
            color: TachiColors.ok,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatBox(
            label: 'CO-SIGN',
            value: '$escalated',
            color: TachiColors.warn,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatBox(
            label: 'BLOCKED',
            value: '$blocked',
            color: TachiColors.err,
          ),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: TachiColors.bgCard,
        border: Border.all(color: TachiColors.borderSubtle),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TachiTheme.display(
              TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TachiTheme.mono(
              const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FirewallRecordCard extends StatelessWidget {
  const _FirewallRecordCard({required this.record});

  final FirewallRecord record;

  @override
  Widget build(BuildContext context) {
    final (badgeColor, icon, label) = switch (record.outcome) {
      FirewallOutcome.allowed => (TachiColors.ok, Icons.check_circle, 'ALLOWED'),
      FirewallOutcome.escalated => (
          TachiColors.warn,
          Icons.pending_actions,
          'ESCALATED'
        ),
      FirewallOutcome.blocked => (TachiColors.err, Icons.gpp_bad, 'BLOCKED'),
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: TachiColors.bgCard,
        border: Border.all(color: TachiColors.borderSubtle),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: badgeColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$label • ${record.reason}',
                  style: TachiTheme.body(
                    TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: badgeColor,
                    ),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${record.amountSats} sats',
                style: TachiTheme.mono(
                  const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            record.goal,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: TachiColors.textMuted),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TactilePress(
                child: OutlinedButton.icon(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      backgroundColor: TachiColors.bgElev1,
                      isScrollControlled: true,
                      builder: (_) => ProofInspectorSheet(record: record),
                    );
                  },
                  icon: const Icon(Icons.verified_outlined, size: 16),
                  label: const Text('Verify Proof'),
                ),
              ),
              if ((record.explorerUrl ?? '').isNotEmpty)
                TactilePress(
                  child: TextButton.icon(
                    onPressed: () => SafeUrlLauncher.openTrustedUrl(
                      record.explorerUrl!,
                    ),
                    icon: const Icon(
                      Icons.open_in_new,
                      size: 16,
                      color: TachiColors.redSoft,
                    ),
                    label: Text(
                      'SignetScan',
                      style: TachiTheme.body(
                        const TextStyle(
                          color: TachiColors.redSoft,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
