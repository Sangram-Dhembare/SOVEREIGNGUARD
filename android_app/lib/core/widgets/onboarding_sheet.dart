import 'package:flutter/material.dart';

import '../../app/theme/tachi_theme.dart';
import 'tactile_press.dart';

/// Single-screen Apple-style overview shown before entering the workspace.
class QuickGuideView extends StatelessWidget {
  const QuickGuideView({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TachiColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: TachiColors.tintRed,
                      border: Border.all(color: TachiColors.borderRed),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.shield_outlined,
                      size: 18,
                      color: TachiColors.redSoft,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'SovereignGuard',
                    style: TachiTheme.body(
                      const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: TachiColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'On-Chain Guardrails\nfor Bitcoin Agents',
                style: TachiTheme.body(
                  const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.18,
                    letterSpacing: -0.4,
                    color: TachiColors.text,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Quick overview of every section before you start.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  children: const [
                    _GuideFeatureRow(
                      icon: Icons.account_balance_wallet_outlined,
                      accentColor: TachiColors.redBright,
                      title: 'Vault & Freeze Switch',
                      description:
                          'Track Signet vault sats, YieldPool APY, and freeze or resume agent execution in one tap.',
                    ),
                    SizedBox(height: 16),
                    _GuideFeatureRow(
                      icon: Icons.pie_chart_outline,
                      accentColor: TachiColors.warn,
                      title: 'Autonomy Pie, Limits & Dry Run',
                      description:
                          'Tap 3-Tier Autonomy to inspect Auto, Co-Sign, and Block zones, adjust limits or presets, and test amounts before sending.',
                    ),
                    SizedBox(height: 16),
                    _GuideFeatureRow(
                      icon: Icons.smart_toy_outlined,
                      accentColor: TachiColors.ok,
                      title: 'Agent Terminal & Red-Team',
                      description:
                          'Run Gemini + Tachi MCP goals, approve Tier-2 co-signs, or launch adversarial drills to test on-chain blocking.',
                    ),
                    SizedBox(height: 16),
                    _GuideFeatureRow(
                      icon: Icons.verified_user_outlined,
                      accentColor: TachiColors.redSoft,
                      title: 'Ledger & Proof Inspector',
                      description:
                          'Review Allowed, Escalated, and Blocked txs, verify local SHA-256 decisionHash proofs, and open SignetScan.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TactilePress(
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onContinue,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Continue to Vault'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideFeatureRow extends StatelessWidget {
  const _GuideFeatureRow({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: TachiColors.bgCard,
        border: Border.all(color: TachiColors.borderSubtle),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TachiTheme.body(
                    const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: TachiColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: TachiTheme.body(
                    const TextStyle(
                      fontSize: 12.5,
                      height: 1.38,
                      color: TachiColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
