import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/finance/data/models/finance_summary_model.dart';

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
}
