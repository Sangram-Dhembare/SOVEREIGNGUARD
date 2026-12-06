import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/tachi_theme.dart';
import '../../../../core/widgets/tactile_press.dart';
import '../../domain/entities/vault_policy.dart';

/// Clickable disclosure card that reveals the 3-Tier Autonomy pie chart on tap.
class AutonomyPieCard extends StatefulWidget {
  const AutonomyPieCard({super.key, required this.draft});

  final VaultPolicy draft;

  @override
  State<AutonomyPieCard> createState() => _AutonomyPieCardState();
}

class _AutonomyPieCardState extends State<AutonomyPieCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final total = draft.dailyCapSats > 0 ? draft.dailyCapSats : 100000;
    final autoAmt = draft.autoExecuteLimitSats.clamp(0, total);
    final coSignAmt = (draft.perTxLimitSats - draft.autoExecuteLimitSats).clamp(0, total - autoAmt);
    final blockAmt = (total - autoAmt - coSignAmt).clamp(0, total);

    return TactilePress(
      pressedScale: 0.985,
      onTap: () => setState(() => _expanded = !_expanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: TachiColors.bgCard,
          border: Border.all(
            color: _expanded ? TachiColors.border : TachiColors.borderSubtle,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: TachiColors.bgChip,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.pie_chart_outline,
                    size: 17,
                    color: TachiColors.redSoft,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '3-Tier Autonomy',
                        style: TachiTheme.body(
                          const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: TachiColors.text,
                          ),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Auto <= ${_compactSats(draft.autoExecuteLimitSats)} · Co-Sign <= ${_compactSats(draft.perTxLimitSats)}',
                        style: TachiTheme.mono(
                          const TextStyle(
                            fontSize: 11,
                            color: TachiColors.textMuted,
                          ),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 22,
                    color: TachiColors.textMuted,
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16, bottom: 4),
                      child: Column(
                        children: [
                          const Divider(
                            height: 1,
                            color: TachiColors.borderSubtle,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween<double>(begin: 0, end: 1),
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutCubic,
                                builder: (context, progress, _) {
                                  return SizedBox(
                                    width: 124,
                                    height: 124,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        CustomPaint(
                                          size: const Size.square(124),
                                          painter: _AutonomyPiePainter(
                                            autoValue: autoAmt.toDouble(),
                                            coSignValue: coSignAmt.toDouble(),
                                            blockValue:
                                                math.max(blockAmt.toDouble(), 1),
                                            sweepProgress: progress,
                                          ),
                                        ),
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              _compactSats(total),
                                              style: TachiTheme.mono(
                                                const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: TachiColors.text,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              'daily cap',
                                              style: TachiTheme.body(
                                                const TextStyle(
                                                  fontSize: 10.5,
                                                  color: TachiColors.textDim,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _TierBreakdownRow(
                                      color: TachiColors.ok,
                                      label: 'Auto-Execute',
                                      range:
                                          '<= ${draft.autoExecuteLimitSats} sats',
                                    ),
                                    const SizedBox(height: 10),
                                    _TierBreakdownRow(
                                      color: TachiColors.warn,
                                      label: 'Human Co-Sign',
                                      range:
                                          '<= ${draft.perTxLimitSats} sats',
                                    ),
                                    const SizedBox(height: 10),
                                    _TierBreakdownRow(
                                      color: TachiColors.redBright,
                                      label: 'Hard Block',
                                      range:
                                          '> ${draft.perTxLimitSats} sats',
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  String _compactSats(int sats) {
    if (sats >= 1000 && sats % 1000 == 0) {
      return '${sats ~/ 1000}k';
    }
    return '$sats';
  }
}

class _TierBreakdownRow extends StatelessWidget {
  const _TierBreakdownRow({
    required this.color,
    required this.label,
    required this.range,
  });

  final Color color;
  final String label;
  final String range;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TachiTheme.body(
                  const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: TachiColors.text,
                  ),
                ),
              ),
              Text(
                range,
                style: TachiTheme.mono(
                  const TextStyle(
                    fontSize: 11,
                    color: TachiColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AutonomyPiePainter extends CustomPainter {
  _AutonomyPiePainter({
    required this.autoValue,
    required this.coSignValue,
    required this.blockValue,
    required this.sweepProgress,
  });

  final double autoValue;
  final double coSignValue;
  final double blockValue;
  final double sweepProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final total = autoValue + coSignValue + blockValue;
    if (total <= 0) return;

    const strokeWidth = 18.0;
    final rect = Offset(strokeWidth / 2, strokeWidth / 2) &
        Size(size.width - strokeWidth, size.height - strokeWidth);
    const gapRadians = 0.05;

    final slices = <(double value, Color color)>[
      if (autoValue > 0) (autoValue, TachiColors.ok),
      if (coSignValue > 0) (coSignValue, TachiColors.warn),
      if (blockValue > 0) (blockValue, TachiColors.redBright),
    ];

    final activeGap = slices.length > 1 ? gapRadians : 0.0;
    final usableRadians = (2 * math.pi - activeGap * slices.length) * sweepProgress;
    var startAngle = -math.pi / 2;

    for (final (val, color) in slices) {
      final sweep = (val / total) * usableRadians;
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep + activeGap;
    }
  }

  @override
  bool shouldRepaint(covariant _AutonomyPiePainter oldDelegate) {
    return oldDelegate.autoValue != autoValue ||
        oldDelegate.coSignValue != coSignValue ||
        oldDelegate.blockValue != blockValue ||
        oldDelegate.sweepProgress != sweepProgress;
  }
}
