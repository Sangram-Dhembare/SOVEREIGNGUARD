import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/di/providers.dart';
import '../../app/theme/tachi_theme.dart';
import '../../features/firewall_ledger/presentation/controllers/firewall_ledger_notifier.dart';
import '../../features/vault_guardrails/presentation/controllers/vault_guardrails_notifier.dart';
import '../network/safe_url_launcher.dart';

/// Tachi-styled live Signet telemetry bar with pulsing status dot, bridge selector, and faucet action.
class SignetStatusBanner extends ConsumerWidget {
  const SignetStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusAsync = ref.watch(tachiStatusProvider);
    final config = ref.watch(envConfigProvider);

    final isUp = statusAsync.hasValue;
    final isError = statusAsync.hasError;
    final dotColor = isUp
        ? TachiColors.ok
        : (isError ? TachiColors.err : TachiColors.warn);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      decoration: BoxDecoration(
        color: TachiColors.bgElev1,
        border: Border.all(
          color: isError ? TachiColors.borderRed : TachiColors.borderSubtle,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: 0.6),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: statusAsync.when(
              data: (status) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Signet · #${status.latestBlockHeight}',
                    style: TachiTheme.body(
                      const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: TachiColors.text,
                      ),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${status.network} · ${config.tachiChainIdHex}',
                    style: TachiTheme.mono(
                      const TextStyle(
                        fontSize: 10.5,
                        color: TachiColors.textMuted,
                      ),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              loading: () => Text(
                'Connecting to Signet...',
                style: TachiTheme.body(
                  const TextStyle(fontSize: 12, color: TachiColors.warn),
                ),
              ),
              error: (err, _) => Text(
                'Signet RPC offline',
                style: TachiTheme.body(
                  const TextStyle(fontSize: 12, color: TachiColors.err),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Configure Agent Bridge URL',
            onPressed: () => showBridgeSheet(context, ref),
            icon: const Icon(Icons.lan_outlined, size: 17, color: TachiColors.textMuted),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Refresh Signet status',
            onPressed: () {
              ref.invalidate(tachiStatusProvider);
              ref.invalidate(vaultGuardrailsProvider);
              ref.invalidate(firewallLedgerProvider);
            },
            icon: const Icon(Icons.refresh, size: 17, color: TachiColors.textMuted),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Open Signet Faucet',
            onPressed: () => SafeUrlLauncher.openTrustedUrl(config.tachiFaucetUrl),
            icon: const Icon(
              Icons.water_drop_outlined,
              size: 17,
              color: TachiColors.redSoft,
            ),
          ),
        ],
      ),
    );
  }

  static void showBridgeSheet(BuildContext context, WidgetRef ref) {
    final current = ref.read(bridgeEndpointProvider);
    final controller = TextEditingController(text: current);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: TachiColors.bgElev1,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            24 + MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AGENT BRIDGE ENDPOINT',
                style: TachiTheme.display(
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text('USB (127.0.0.1)'),
                    onPressed: () => controller.text = 'http://127.0.0.1:8080',
                  ),
                  ActionChip(
                    label: const Text('Emulator (10.0.2.2)'),
                    onPressed: () => controller.text = 'http://10.0.2.2:8080',
                  ),
                  ActionChip(
                    label: const Text('LAN (Custom)'),
                    onPressed: () =>
                        controller.text = optionalLanBridgeUrl.isNotEmpty
                            ? optionalLanBridgeUrl
                            : 'http://192.168.1.100:8080',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                style: TachiTheme.mono(const TextStyle(fontSize: 12.5)),
                decoration: const InputDecoration(
                  labelText: 'Local/Private HTTP or HTTPS URL',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final found = await ref
                            .read(bridgeEndpointProvider.notifier)
                            .autoDetect();
                        if (!sheetCtx.mounted) return;
                        if (found != null) {
                          controller.text = found;
                          ref.invalidate(vaultGuardrailsProvider);
                          ref.invalidate(firewallLedgerProvider);
                          Navigator.pop(sheetCtx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Connected: $found')),
                          );
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No reachable bridge found on Emulator, USB, or LAN.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.radar, size: 16),
                      label: const Text('AUTO-DETECT'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final ok = ref
                            .read(bridgeEndpointProvider.notifier)
                            .setEndpoint(controller.text);
                        if (!ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Blocked: use HTTPS or local/LAN IP (127.0.0.1, 10.x, 192.168.x)',
                              ),
                            ),
                          );
                          return;
                        }
                        ref.invalidate(vaultGuardrailsProvider);
                        ref.invalidate(firewallLedgerProvider);
                        Navigator.pop(sheetCtx);
                      },
                      child: const Text('APPLY'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
