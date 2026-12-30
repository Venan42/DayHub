import '../../domain/entities/finance_summary.dart';

class FinanceSummaryModel {
  const FinanceSummaryModel({
    required this.totalBalance,
    required this.monthlySubscriptionCost,
    required this.yearlySubscriptionCost,
  });

  factory FinanceSummaryModel.fromJson(Map<String, dynamic> json) {
    return FinanceSummaryModel(
      totalBalance: _readTotal(json['total_balance']),
      monthlySubscriptionCost: _readTotal(
        json['monthly_subscription_cost'],
      ),
      yearlySubscriptionCost: _readTotal(json['yearly_subscription_cost']),
    );
  }

  final String totalBalance;
  final String monthlySubscriptionCost;
  final String yearlySubscriptionCost;

  FinanceSummary toEntity() {
    return FinanceSummary(
      totalBalance: totalBalance,
      monthlySubscriptionCost: monthlySubscriptionCost,
      yearlySubscriptionCost: yearlySubscriptionCost,
    );
  }

  static String _readTotal(dynamic response) {
    if (response is! Map || response['total_money'] is! String) {
      throw const FormatException('Resposta financeira inválida.');
    }
    return response['total_money'] as String;
  }
}
