import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/providers.dart';
import '../../../../app/theme/tachi_theme.dart';
import '../../../../core/network/safe_url_launcher.dart';
import '../../../firewall_ledger/domain/entities/firewall_record.dart';
import '../../domain/usecases/verify_decision_hash.dart';

final verifyDecisionHashProvider = Provider<VerifyDecisionHash>((ref) {
  return VerifyDecisionHash(ref.watch(attestationHasherProvider));
});

/// Tachi-styled proof verification sheet comparing local Dart SHA-256 vs on-chain decisionHash.
class ProofInspectorSheet extends ConsumerWidget {
  const ProofInspectorSheet({super.key, required this.record});

  final FirewallRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verifier = ref.watch(verifyDecisionHashProvider);
    final proof = verifier(record);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    proof.isMatch ? Icons.verified : Icons.warning_amber,
                    color: proof.isMatch ? TachiColors.ok : TachiColors.err,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      proof.isMatch
                          ? 'PROOF VERIFIED ON SIGNET'
                          : 'HASH MISMATCH',
                      style: TachiTheme.display(
                        TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: proof.isMatch ? TachiColors.ok : TachiColors.err,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'ON-CHAIN DECISIONHASH',
                style: TachiTheme.display(
                  const TextStyle(fontSize: 11, color: TachiColors.textMuted),
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                proof.onChainHash,
                style: TachiTheme.mono(
                  const TextStyle(fontSize: 11.5, color: Colors.white),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'LOCAL DART SHA-256',
                style: TachiTheme.display(
                  const TextStyle(fontSize: 11, color: TachiColors.textMuted),
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                proof.computedHash,
                style: TachiTheme.mono(
                  const TextStyle(fontSize: 11.5, color: Colors.white),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'CANONICAL REASONING PAYLOAD',
                style: TachiTheme.display(
                  const TextStyle(fontSize: 11, color: TachiColors.textMuted),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: TachiColors.bgField,
                  border: Border.all(color: TachiColors.border),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Container(
                  decoration: const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: TachiColors.red, width: 3),
                    ),
                  ),
                  padding: const EdgeInsets.all(10),
                  child: SelectableText(
                    proof.canonicalJson,
                    style: TachiTheme.mono(
                      const TextStyle(fontSize: 11.5, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(
                            text:
                                'tx=${record.txHash ?? "none"}\ndecisionHash=${proof.onChainHash}\npayload=${proof.canonicalJson}',
                          ),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Audit receipt copied')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy Receipt'),
                    ),
                  ),
                  if ((record.explorerUrl ?? '').isNotEmpty) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => SafeUrlLauncher.openTrustedUrl(
                          record.explorerUrl!,
                        ),
                        icon: const Icon(Icons.open_in_new, size: 16),
                        label: const Text('Explorer'),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
