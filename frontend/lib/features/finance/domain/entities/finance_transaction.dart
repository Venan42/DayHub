enum FinanceTransactionType { income, outcome }

class FinanceTransaction {
  const FinanceTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    this.counterparty,
    this.category,
    this.description,
  });

  final String id;
  final FinanceTransactionType type;
  final String amount;
  final DateTime date;
  final String? counterparty;
  final String? category;
  final String? description;
}
