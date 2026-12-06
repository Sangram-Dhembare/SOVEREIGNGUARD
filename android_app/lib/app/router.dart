import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/onboarding_sheet.dart';
import '../core/widgets/signet_status_banner.dart';
import '../core/widgets/tactile_press.dart';
import '../features/agent_terminal/presentation/screens/agent_terminal_screen.dart';
import '../features/firewall_ledger/presentation/screens/firewall_ledger_screen.dart';
import '../features/vault_guardrails/presentation/screens/vault_guardrails_screen.dart';
import 'di/providers.dart';
import 'theme/tachi_theme.dart';

/// App navigation routes across Vault, Agent Terminal, and Firewall Ledger.
final appRouter = GoRouter(
  initialLocation: '/vault',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return _AppShellScaffold(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/vault',
              builder: (context, state) => const VaultGuardrailsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/agent',
              builder: (context, state) => const AgentTerminalScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/ledger',
              builder: (context, state) => const FirewallLedgerScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class _AppShellScaffold extends ConsumerWidget {
  const _AppShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completedGuide = ref.watch(onboardingCompletedProvider);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: !completedGuide
          ? QuickGuideView(
              key: const ValueKey('quick-guide'),
              onContinue: () =>
                  ref.read(onboardingCompletedProvider.notifier).markCompleted(),
            )
          : Scaffold(
              key: const ValueKey('main-shell'),
              appBar: AppBar(
                toolbarHeight: 46,
                titleSpacing: 16,
                title: Row(
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 15,
                      color: TachiColors.redSoft,
                    ),
                    const SizedBox(width: 6),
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
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: TachiColors.bgCard,
                        border: Border.all(color: TachiColors.borderSubtle),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'SATVM',
                        style: TachiTheme.mono(
                          const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: TachiColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    TactilePress(
                      onTap: () => ref
                          .read(onboardingCompletedProvider.notifier)
                          .showAgain(),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.help_outline,
                          size: 18,
                          color: TachiColors.textDim,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              body: Column(
                children: [
                  const SignetStatusBanner(),
                  Expanded(child: navigationShell),
                ],
              ),
              bottomNavigationBar: Container(
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: TachiColors.borderSubtle, width: 1),
                  ),
                ),
                child: NavigationBar(
                  height: 66,
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: (index) {
                    navigationShell.goBranch(
                      index,
                      initialLocation: index == navigationShell.currentIndex,
                    );
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.shield_outlined),
                      selectedIcon: Icon(Icons.shield, color: Colors.white),
                      label: 'Vault',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.smart_toy_outlined),
                      selectedIcon: Icon(Icons.smart_toy, color: Colors.white),
                      label: 'Agent',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon:
                          Icon(Icons.receipt_long, color: Colors.white),
                      label: 'Ledger',
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
