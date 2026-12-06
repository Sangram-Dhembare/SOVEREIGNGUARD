import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/providers.dart';
import '../../../../app/theme/tachi_theme.dart';
import '../../../../core/network/safe_url_launcher.dart';
import '../../../../core/widgets/signet_status_banner.dart';
import '../../../../core/widgets/tactile_press.dart';
import '../../domain/entities/policy_preset.dart';
import '../../domain/entities/vault_policy.dart';
import '../controllers/vault_guardrails_notifier.dart';
import '../state/vault_guardrails_state.dart';
import '../widgets/autonomy_pie_card.dart';

/// Simplistic Apple-inspired Vault overview, expandable 3-tier pie chart, and guardrails.
class VaultGuardrailsScreen extends ConsumerStatefulWidget {
  const VaultGuardrailsScreen({super.key});

  @override
  ConsumerState<VaultGuardrailsScreen> createState() =>
      _VaultGuardrailsScreenState();
}

class _VaultGuardrailsScreenState extends ConsumerState<VaultGuardrailsScreen> {
  final _dryRunController = TextEditingController(text: '15000');

  @override
  void dispose() {
    _dryRunController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(vaultGuardrailsProvider);
    final notifier = ref.read(vaultGuardrailsProvider.notifier);

    return asyncState.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: TachiColors.redBright),
      ),
      error: (err, _) => _ErrorRetryView(
        message: err.toString(),
        endpointUrl: ref.watch(bridgeEndpointProvider),
        onRetry: () {
          ref.invalidate(tachiStatusProvider);
          notifier.refresh();
        },
        onAutoDetect: () async {
          ref.invalidate(tachiStatusProvider);
          await ref.read(bridgeEndpointProvider.notifier).autoDetect();
          await notifier.refresh();
        },
        onConfigureEndpoint: () =>
            SignetStatusBanner.showBridgeSheet(context, ref),
      ),
      data: (state) => _buildContent(context, state, notifier),
    );
  }

  Widget _buildContent(
    BuildContext context,
    VaultGuardrailsState state,
    VaultGuardrailsNotifier notifier,
  ) {
    final onChain = state.onChainPolicy;
    final draft = state.draftPolicy;
    final config = ref.watch(envConfigProvider);

    return RefreshIndicator(
      color: TachiColors.redBright,
      backgroundColor: TachiColors.bgCard,
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          if (!onChain.deployed)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: TachiColors.tintRed,
                border: Border.all(color: TachiColors.borderRed),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Contracts not deployed on Signet — showing template policy.',
                style: TachiTheme.body(
                  const TextStyle(fontSize: 12.5, color: TachiColors.warn),
                ),
              ),
            ),
          _VaultHeroCard(
            policy: onChain,
            isSubmitting: state.isSubmitting,
            onTogglePause: notifier.togglePause,
          ),
          const SizedBox(height: 12),
          AutonomyPieCard(draft: draft),
          const SizedBox(height: 12),
          _PolicySlidersCard(
            draft: draft,
            hasUnsavedChanges: state.hasUnsavedChanges,
            isSubmitting: state.isSubmitting,
            onApplyPreset: notifier.applyPreset,
            onChanged: notifier.updateDraftLimits,
            onSave: notifier.savePolicyToSignet,
          ),
          const SizedBox(height: 12),
          _DryRunCard(
            controller: _dryRunController,
            state: state,
            onSimulate: () {
              final amt = int.tryParse(_dryRunController.text.trim()) ?? 0;
              notifier.runDryRunSimulation(amt);
            },
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: Column(
              children: [
                if (state.feedbackMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF072814),
                      border: Border.all(color: TachiColors.ok),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.check_circle_outline,
                        color: TachiColors.ok,
                      ),
                      title: Text(
                        state.feedbackMessage!,
                        style: const TextStyle(color: Colors.white, fontSize: 13.5),
                      ),
                      trailing: (state.lastTxHash ?? '').isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.open_in_new, color: Colors.white),
                              onPressed: () => SafeUrlLauncher.openTrustedUrl(
                                config.explorerTxUrl(state.lastTxHash!),
                              ),
                            )
                          : null,
                    ),
                  ),
                ],
                if (state.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: TachiColors.tintRed,
                      border: Border.all(color: TachiColors.borderRed),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.error_outline,
                        color: TachiColors.err,
                      ),
                      title: Text(
                        state.errorMessage!,
                        style: const TextStyle(color: TachiColors.err, fontSize: 13.5),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VaultHeroCard extends StatelessWidget {
  const _VaultHeroCard({
    required this.policy,
    required this.isSubmitting,
    required this.onTogglePause,
  });

  final VaultPolicy policy;
  final bool isSubmitting;
  final ValueChanged<bool> onTogglePause;

  @override
  Widget build(BuildContext context) {
    final apyPct = (policy.poolApyBps / 100).toStringAsFixed(2);
    final shortVault = policy.vaultAddress.length > 12
        ? '${policy.vaultAddress.substring(0, 6)}...${policy.vaultAddress.substring(policy.vaultAddress.length - 4)}'
        : policy.vaultAddress;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            policy.paused ? TachiColors.tintRed : const Color(0xFF170505),
            TachiColors.bgCard,
          ],
        ),
        border: Border.all(
          color: policy.paused ? TachiColors.redBright : TachiColors.borderSubtle,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vault Balance',
                      style: TachiTheme.body(
                        const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: TachiColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${policy.vaultBalanceSats} sats',
                      style: TachiTheme.mono(
                        const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: TachiColors.text,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'YieldPool $apyPct% APY · ${policy.poolTvlSats} sats TVL',
                      style: TachiTheme.body(
                        const TextStyle(
                          fontSize: 12.5,
                          color: TachiColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TactilePress(
                onTap: isSubmitting ? null : () => onTogglePause(!policy.paused),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: policy.paused
                        ? TachiColors.tintRed
                        : const Color(0xFF072814),
                    border: Border.all(
                      color: policy.paused ? TachiColors.err : TachiColors.ok,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        policy.paused ? Icons.pause_circle : Icons.check_circle,
                        size: 14,
                        color: policy.paused ? TachiColors.err : TachiColors.ok,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        policy.paused ? 'FROZEN' : 'ACTIVE',
                        style: TachiTheme.mono(
                          TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: policy.paused ? TachiColors.err : TachiColors.ok,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: policy.dailyUsageRatio,
              minHeight: 4,
              backgroundColor: const Color(0xFF1F1F1F),
              color: policy.dailyUsageRatio > 0.85
                  ? TachiColors.warn
                  : TachiColors.redBright,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Daily ${policy.dailySpentSats} / ${policy.dailyCapSats} sats',
                  style: TachiTheme.mono(
                    const TextStyle(fontSize: 11, color: TachiColors.textMuted),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (shortVault.isNotEmpty)
                Text(
                  shortVault,
                  style: TachiTheme.mono(
                    const TextStyle(fontSize: 11, color: TachiColors.textDim),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PolicySlidersCard extends StatelessWidget {
  const _PolicySlidersCard({
    required this.draft,
    required this.hasUnsavedChanges,
    required this.isSubmitting,
    required this.onApplyPreset,
    required this.onChanged,
    required this.onSave,
  });

  final VaultPolicy draft;
  final bool hasUnsavedChanges;
  final bool isSubmitting;
  final ValueChanged<PolicyPreset> onApplyPreset;
  final void Function({
    int? autoExecuteLimitSats,
    int? perTxLimitSats,
    int? dailyCapSats,
    int? cooldownSeconds,
  }) onChanged;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TachiColors.bgCard,
        border: Border.all(color: TachiColors.borderSubtle),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'On-Chain Guardrail Rules',
            style: TachiTheme.body(
              const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: TachiColors.text,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in PolicyPreset.presets)
                TactilePress(
                  enabled: !isSubmitting,
                  child: ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(preset.name),
                    onPressed:
                        isSubmitting ? null : () => onApplyPreset(preset),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _SimpleLimitSlider(
            label: 'Auto-Execute Limit',
            value: draft.autoExecuteLimitSats.toDouble().clamp(1000, 100000),
            min: 1000,
            max: 100000,
            unit: 'sats',
            onChanged: (v) => onChanged(autoExecuteLimitSats: v.round()),
          ),
          const Divider(height: 12, color: TachiColors.borderSubtle),
          _SimpleLimitSlider(
            label: 'Per-Transaction Cap',
            value: draft.perTxLimitSats.toDouble().clamp(1000, 150000),
            min: 1000,
            max: 150000,
            unit: 'sats',
            onChanged: (v) => onChanged(perTxLimitSats: v.round()),
          ),
          const Divider(height: 12, color: TachiColors.borderSubtle),
          _SimpleLimitSlider(
            label: '24h Daily Spend Cap',
            value: draft.dailyCapSats.toDouble().clamp(5000, 250000),
            min: 5000,
            max: 250000,
            unit: 'sats',
            onChanged: (v) => onChanged(dailyCapSats: v.round()),
          ),
          const Divider(height: 12, color: TachiColors.borderSubtle),
          _SimpleLimitSlider(
            label: 'Cooldown Window',
            value: draft.cooldownSeconds.toDouble().clamp(0, 180),
            min: 0,
            max: 180,
            unit: 'sec',
            onChanged: (v) => onChanged(cooldownSeconds: v.round()),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TactilePress(
                enabled: hasUnsavedChanges && !isSubmitting,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed:
                        (!hasUnsavedChanges || isSubmitting) ? null : onSave,
                    child: isSubmitting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            hasUnsavedChanges
                                ? 'Save Guardrails to Signet'
                                : 'Synced On-Chain',
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SimpleLimitSlider extends StatelessWidget {
  const _SimpleLimitSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TachiTheme.body(
                  const TextStyle(
                    fontSize: 13,
                    color: TachiColors.textMuted,
                  ),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${value.round()} $unit',
              style: TachiTheme.mono(
                const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: TachiColors.text,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 2.5,
            tickMarkShape: SliderTickMarkShape.noTickMark,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: 20,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _DryRunCard extends StatelessWidget {
  const _DryRunCard({
    required this.controller,
    required this.state,
    required this.onSimulate,
  });

  final TextEditingController controller;
  final VaultGuardrailsState state;
  final VoidCallback onSimulate;

  @override
  Widget build(BuildContext context) {
    final sim = state.dryRunResult;

    return Container(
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
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  style: TachiTheme.mono(const TextStyle(fontSize: 14)),
                  decoration: const InputDecoration(
                    labelText: 'Pre-Flight Test (sats)',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              TactilePress(
                enabled: !state.isSimulating,
                child: FilledButton(
                  onPressed: state.isSimulating ? null : onSimulate,
                  child: const Text('Dry Run'),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: sim != null
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: sim.allowed
                            ? const Color(0xFF072814)
                            : (sim.needsEscalation
                                ? const Color(0xFF2B1C04)
                                : TachiColors.tintRed),
                        border: Border.all(
                          color: sim.allowed
                              ? TachiColors.ok
                              : (sim.needsEscalation
                                  ? TachiColors.warn
                                  : TachiColors.err),
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            sim.allowed
                                ? Icons.check_circle
                                : (sim.needsEscalation
                                    ? Icons.pending_actions
                                    : Icons.block),
                            size: 16,
                            color: sim.allowed
                                ? TachiColors.ok
                                : (sim.needsEscalation
                                    ? TachiColors.warn
                                    : TachiColors.err),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Policy Check: ${sim.reason}',
                              style: TachiTheme.mono(
                                const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _ErrorRetryView extends StatelessWidget {
  const _ErrorRetryView({
    required this.message,
    required this.endpointUrl,
    required this.onRetry,
    required this.onAutoDetect,
    required this.onConfigureEndpoint,
  });

  final String message;
  final String endpointUrl;
  final VoidCallback onRetry;
  final Future<void> Function() onAutoDetect;
  final VoidCallback onConfigureEndpoint;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.link_off, size: 44, color: TachiColors.err),
            const SizedBox(height: 12),
            Text(
              'Bridge: $endpointUrl',
              textAlign: TextAlign.center,
              style: TachiTheme.mono(
                const TextStyle(fontSize: 11.5, color: TachiColors.warn),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TachiTheme.body(
                const TextStyle(fontSize: 13, color: TachiColors.textMuted),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                TactilePress(
                  child: FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ),
                TactilePress(
                  child: OutlinedButton.icon(
                    onPressed: onAutoDetect,
                    icon: const Icon(Icons.radar, size: 18),
                    label: const Text('Auto-Detect'),
                  ),
                ),
                TactilePress(
                  child: OutlinedButton.icon(
                    onPressed: onConfigureEndpoint,
                    icon: const Icon(Icons.lan_outlined, size: 18),
                    label: const Text('Endpoint'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
