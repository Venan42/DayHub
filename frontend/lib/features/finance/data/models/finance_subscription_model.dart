import '../../domain/entities/finance_subscription.dart';

class FinanceSubscriptionModel {
  const FinanceSubscriptionModel({
    required this.id,
    required this.brandName,
    required this.billingCycle,
    required this.amount,
    required this.dateAssigned,
    required this.isActive,
  });

  factory FinanceSubscriptionModel.fromJson(Map<String, dynamic> json) {
    final rawDate = json['date_assigned'];
    final rawActive = json['is_active'];
    final rawCycle = json['billing_cycle'];
    if (rawDate is! String ||
        rawActive is! bool ||
        (rawCycle != 'monthly' && rawCycle != 'yearly')) {
      throw const FormatException('Resposta de assinatura inválida.');
    }

    return FinanceSubscriptionModel(
      id: _readString(json, 'id'),
      brandName: _readString(json, 'brand_name'),
      billingCycle: rawCycle as String,
      amount: _readString(json, 'amount'),
      dateAssigned: DateTime.parse(rawDate),
      isActive: rawActive,
    );
  }

  final String id;
  final String brandName;
  final String billingCycle;
  final String amount;
  final DateTime dateAssigned;
  final bool isActive;

  FinanceSubscription toEntity() => FinanceSubscription(
    id: id,
    brandName: brandName,
    billingCycle: billingCycle,
    amount: amount,
    dateAssigned: dateAssigned,
    isActive: isActive,
  );

  static String _readString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Resposta de assinatura inválida: $key.');
    }
    return value;
  }
}
