import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:frontend/features/finance/domain/entities/finance_subscription.dart';
import 'package:frontend/features/finance/domain/entities/finance_summary.dart';
import 'package:frontend/features/finance/domain/entities/credit_card.dart';
import 'package:frontend/features/finance/domain/entities/finance_transaction.dart';
import 'package:frontend/features/finance/domain/entities/piggy_bank.dart';
import 'package:frontend/features/finance/domain/entities/wallet.dart';
import 'package:frontend/features/finance/domain/repositories/finance_repository.dart';
import 'package:frontend/features/finance/presentation/providers/finance_providers.dart';
import 'package:frontend/features/finance/presentation/screens/piggy_banks_screen.dart';
import 'package:frontend/features/finance/presentation/screens/credit_cards_screen.dart';
import 'package:frontend/features/finance/presentation/screens/finance_transactions_screen.dart';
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

    final nameField = tester.getRect(find.byType(TextFormField).at(0));
    final balanceField = tester.getRect(find.byType(TextFormField).at(1));
    expect(balanceField.top - nameField.bottom, greaterThanOrEqualTo(12));
  });

  testWidgets(
    'piggy bank screen opens contribution form with wallet selection',
    (tester) async {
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
    },
  );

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

  testWidgets('credit card screen opens its prefilled edit form', (
    tester,
  ) async {
    final repository = _RecordingCreditCardRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(repository),
          financeCreditCardsProvider.overrideWith(
            (ref) async => [
              CreditCard(
                id: 'card-1',
                name: 'Cartão principal',
                bank: 'Banco',
                limit: '5000.00',
                closingDay: 10,
                dueDay: 17,
                lastFour: '1234',
                expirationDate: DateTime(2028, 12, 31),
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: CreditCardsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cartão principal'), findsOneWidget);
    expect(find.text('R\$ 5.000,00'), findsOneWidget);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    expect(find.text('Editar cartão'), findsOneWidget);
    expect(find.text('Cadastrar'), findsNothing);
    expect(find.text('Salvar'), findsOneWidget);
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(repository.updatedCardId, 'card-1');
  });

  testWidgets('transactions screen displays the complete movement history', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeTransactionsProvider.overrideWith(
            (ref) async => [
              FinanceTransaction(
                id: 'income-1',
                type: FinanceTransactionType.income,
                amount: '100.00',
                date: DateTime(2026, 12, 1),
                counterparty: 'Salário',
              ),
              FinanceTransaction(
                id: 'outcome-1',
                type: FinanceTransactionType.outcome,
                amount: '25.00',
                date: DateTime(2026, 12, 2),
                counterparty: 'Mercado',
              ),
            ],
          ),
        ],
        child: const MaterialApp(home: FinanceTransactionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Salário'), findsOneWidget);
    expect(find.text('Mercado'), findsOneWidget);
    expect(find.text('R\$ 100,00'), findsOneWidget);
    expect(find.text('R\$ 25,00'), findsOneWidget);
  });
}

class _RecordingCreditCardRepository implements FinanceRepository {
  String? updatedCardId;

  @override
  Future<CreditCard> updateCreditCard({
    required String id,
    required String name,
    required String bank,
    required String limit,
    required int closingDay,
    required int dueDay,
    required String lastFour,
    required DateTime expirationDate,
  }) async {
    updatedCardId = id;
    return CreditCard(
      id: id,
      name: name,
      bank: bank,
      limit: limit,
      closingDay: closingDay,
      dueDay: dueDay,
      lastFour: lastFour,
      expirationDate: expirationDate,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
