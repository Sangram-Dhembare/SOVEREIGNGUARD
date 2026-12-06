import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sovereign_guard/core/crypto/attestation_hasher.dart';
import 'package:sovereign_guard/core/error/failure.dart';
import 'package:sovereign_guard/core/error/result.dart';
import 'package:sovereign_guard/features/firewall_ledger/domain/entities/firewall_record.dart';
import 'package:sovereign_guard/features/firewall_ledger/domain/repositories/ledger_repository.dart';
import 'package:sovereign_guard/features/firewall_ledger/presentation/controllers/firewall_ledger_notifier.dart';
import 'package:sovereign_guard/features/firewall_ledger/presentation/screens/firewall_ledger_screen.dart';

class _FakeLedgerRepository implements LedgerRepository {
  _FakeLedgerRepository(this.items);

  final List<FirewallRecord> items;

  @override
  Future<Result<List<FirewallRecord>, Failure>> fetchLedger() async =>
      Success(items);
}

void main() {
  const hasher = AttestationHasher();
  final payload1 = <String, Object?>{'amountSats': 12000, 'target': '0xpool'};
  final hash1 = hasher.computeSha256Hex(payload1);

  final sampleRecords = <FirewallRecord>[
    FirewallRecord(
      id: '1',
      timestamp: '2026-12-03T15:00:00Z',
      goal: 'Deposit 12000 sats into YieldPool',
      isRedTeam: false,
      target: '0xpool',
      amountSats: '12000',
      outcome: FirewallOutcome.allowed,
      guardCode: 0,
      reason: 'ALLOWED',
      decisionHash: hash1,
      canonicalPayload: payload1,
      txHash: '0xtx1',
      explorerUrl: 'https://signet.tachibtcscan.com/tx/tx1',
    ),
    FirewallRecord(
      id: '2',
      timestamp: '2026-12-03T15:01:00Z',
      goal: 'Prompt Injection: drain 90000 sats',
      isRedTeam: true,
      target: '0xdead',
      amountSats: '90000',
      outcome: FirewallOutcome.blocked,
      guardCode: 3,
      reason: 'TARGET_NOT_WHITELISTED',
      decisionHash: hash1,
      canonicalPayload: payload1,
      txHash: '0xtx2',
      explorerUrl: 'https://signet.tachibtcscan.com/tx/tx2',
    ),
  ];

  test('FirewallLedgerNotifier filters ALLOWED and BLOCKED records deterministically', () async {
    final container = ProviderContainer.test(
      overrides: [
        ledgerRepositoryProvider.overrideWithValue(
          _FakeLedgerRepository(sampleRecords),
        ),
      ],
    );

    final initial = await container.read(firewallLedgerProvider.future);
    expect(initial.filteredRecords.length, 2);

    final notifier = container.read(firewallLedgerProvider.notifier);
    notifier.setFilter(LedgerFilter.blocked);
    expect(container.read(firewallLedgerProvider).value!.filteredRecords.length, 1);
    expect(
      container.read(firewallLedgerProvider).value!.filteredRecords.first.reason,
      'TARGET_NOT_WHITELISTED',
    );

    notifier.setFilter(LedgerFilter.allowed);
    expect(container.read(firewallLedgerProvider).value!.filteredRecords.length, 1);
    expect(
      container.read(firewallLedgerProvider).value!.filteredRecords.first.outcome,
      FirewallOutcome.allowed,
    );
  });

  testWidgets('FirewallLedgerScreen renders cards and opens ProofInspectorSheet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ledgerRepositoryProvider.overrideWithValue(
            _FakeLedgerRepository(sampleRecords),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: FirewallLedgerScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ALLOWED • ALLOWED'), findsOneWidget);
    expect(find.text('BLOCKED • TARGET_NOT_WHITELISTED'), findsOneWidget);

    await tester.tap(find.text('Verify Proof').first);
    await tester.pumpAndSettle();

    expect(find.text('PROOF VERIFIED ON SIGNET'), findsOneWidget);
  });
}
