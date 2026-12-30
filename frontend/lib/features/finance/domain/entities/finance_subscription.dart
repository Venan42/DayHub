class FinanceSubscription {
  const FinanceSubscription({
    required this.id,
    required this.brandName,
    required this.billingCycle,
    required this.amount,
    required this.dateAssigned,
    required this.isActive,
  });

  final String id;
  final String brandName;
  final String billingCycle;
  final String amount;
  final DateTime dateAssigned;
  final bool isActive;
}
