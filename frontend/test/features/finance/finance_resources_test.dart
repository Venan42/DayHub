import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:frontend/features/finance/domain/entities/finance_subscription.dart';
import 'package:frontend/features/finance/domain/entities/finance_summary.dart';
import 'package:frontend/features/finance/domain/entities/piggy_bank.dart';
import 'package:frontend/features/finance/domain/entities/wallet.dart';
import 'package:frontend/features/finance/presentation/providers/finance_providers.dart';
import 'package:frontend/features/finance/presentation/screens/piggy_banks_screen.dart';
import 'package:frontend/features/finance/presentation/screens/subscriptions_screen.dart';
import 'package:frontend/features/finance/presentation/screens/wallets_screen.dart';

void main() {
  testWidgets('wallet screen lists wallets and opens the create form', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeWalletsProvider.overrideWith(
            (ref) async => const [
              Wallet(
                id: 'wallet-1',
                name: 'Conta principal',
                balance: '850.00',
                category: 'bank',
                bank: 'Banco',
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: WalletsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Conta principal'), findsOneWidget);
    expect(find.text('R\$ 850,00'), findsOneWidget);

    await tester.tap(find.text('Nova carteira'));
    await tester.pumpAndSettle();

    expect(find.text('Nova carteira'), findsNWidgets(2));
    expect(find.text('Saldo inicial'), findsOneWidget);
  });

  testWidgets('piggy bank screen opens contribution form with wallet selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financePiggyBanksProvider.overrideWith(
            (ref) async => const [
              PiggyBank(
                id: 'piggy-1',
                name: 'Viagem',
                stored: '120.00',
                objective: '1000.00',
              ),
            ],
          ),
          financeWalletsProvider.overrideWith(
            (ref) async => const [
              Wallet(
                id: 'wallet-1',
                name: 'Conta principal',
                balance: '850.00',
                category: 'bank',
                bank: 'Banco',
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: PiggyBanksScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Viagem'), findsOneWidget);
    expect(find.text('R\$ 120,00'), findsOneWidget);
    await tester.tap(find.text('Fazer aporte'));
    await tester.pumpAndSettle();

    expect(find.text('Aporte ao cofrinho'), findsOneWidget);
    expect(find.text('Carteira de origem'), findsOneWidget);
  });

  testWidgets('subscription screen shows totals and create action', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeSummaryProvider.overrideWith(
            (ref) async => const FinanceSummary(
              totalBalance: '100.00',
              monthlySubscriptionCost: '25.00',
              yearlySubscriptionCost: '300.00',
            ),
          ),
          financeSubscriptionsProvider.overrideWith(
            (ref) async => [
              FinanceSubscription(
                id: 'subscription-1',
                brandName: 'Streaming',
                billingCycle: 'monthly',
                amount: '25.00',
                dateAssigned: DateTime(2026, 12, 1),
                isActive: true,
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: SubscriptionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Streaming'), findsOneWidget);
    expect(find.text('R\$ 300,00'), findsOneWidget);

    await tester.tap(find.text('Nova assinatura'));
    await tester.pumpAndSettle();
    expect(find.text('Nova assinatura'), findsNWidgets(2));
    expect(find.text('Cobrança'), findsOneWidget);
  });
}
