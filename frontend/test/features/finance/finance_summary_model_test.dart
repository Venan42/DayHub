import 'package:frontend/features/finance/data/models/finance_transaction_model.dart';
import 'package:frontend/features/finance/data/models/credit_card_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/finance/data/models/finance_summary_model.dart';
import 'package:frontend/features/finance/data/models/finance_subscription_model.dart';
import 'package:frontend/features/finance/data/models/piggy_bank_model.dart';
import 'package:frontend/features/finance/data/models/wallet_model.dart';
import 'package:frontend/features/finance/domain/entities/finance_transaction.dart';

void main() {
  test('maps finance API totals into the domain entity', () {
    final model = FinanceSummaryModel.fromJson({
      'total_balance': {'total_money': '1250.00'},
      'monthly_subscription_cost': {'total_money': '19.99'},
      'yearly_subscription_cost': {'total_money': '239.88'},
    });

    final entity = model.toEntity();

    expect(entity.totalBalance, '1250.00');
    expect(entity.monthlySubscriptionCost, '19.99');
    expect(entity.yearlySubscriptionCost, '239.88');
  });

  test('rejects API responses with an invalid total', () {
    expect(
      () => FinanceSummaryModel.fromJson({
        'total_balance': {'total_money': 1250},
        'monthly_subscription_cost': {'total_money': '19.99'},
        'yearly_subscription_cost': {'total_money': '239.88'},
      }),
      throwsFormatException,
    );
  });

  test('maps income and outcome transactions into typed domain entities', () {
    final income = FinanceTransactionModel.fromJson({
      'id': 'income-1',
      'transaction_type': 'income',
      'amount': '250.50',
      'counterparty': 'Salário',
      'category': 'work',
      'description': 'Pagamento',
      'date': '2026-12-01T10:00:00Z',
    }).toEntity();
    final outcome = FinanceTransactionModel.fromJson({
      'id': 'outcome-1',
      'transaction_type': 'outcome',
      'amount': '12.30',
      'counterparty': 'Café',
      'category': 'food',
      'description': null,
      'date': '2026-12-02T10:00:00Z',
    }).toEntity();

    expect(income.type, FinanceTransactionType.income);
    expect(income.amount, '250.50');
    expect(outcome.type, FinanceTransactionType.outcome);
    expect(outcome.counterparty, 'Café');
  });

  test('maps wallet API values into the wallet entity', () {
    final wallet = WalletModel.fromJson({
      'id': 'wallet-1',
      'name': 'Conta principal',
      'balance': '500.00',
      'category': 'bank',
      'bank': 'Banco',
    }).toEntity();

    expect(wallet.id, 'wallet-1');
    expect(wallet.balance, '500.00');
    expect(wallet.bank, 'Banco');
  });

  test('maps piggy bank and subscription API responses', () {
    final piggyBank = PiggyBankModel.fromJson({
      'id': 'piggy-1',
      'name': 'Viagem',
      'stored': '120.00',
      'objective': '1000.00',
      'get_until': '2027-06-30T00:00:00Z',
    }).toEntity();
    final subscription = FinanceSubscriptionModel.fromJson({
      'id': 'subscription-1',
      'brand_name': 'Streaming',
      'billing_cycle': 'monthly',
      'amount': '29.90',
      'date_assigned': '2026-12-01T10:00:00Z',
      'is_active': true,
    }).toEntity();

    expect(piggyBank.stored, '120.00');
    expect(piggyBank.objective, '1000.00');
    expect(subscription.brandName, 'Streaming');
    expect(subscription.isActive, isTrue);
  });

  test('maps credit card API response into its domain entity', () {
    final card = CreditCardModel.fromJson({
      'id': 'card-1',
      'name': 'Cartão principal',
      'bank': 'Banco',
      'limit': '5000.00',
      'closing_day': 10,
      'due_day': 17,
      'last_four': '1234',
      'expiration_date': '2028-12-31',
    }).toEntity();

    expect(card.id, 'card-1');
    expect(card.limit, '5000.00');
    expect(card.lastFour, '1234');
    expect(card.expirationDate, DateTime(2028, 12, 31));
  });
}
