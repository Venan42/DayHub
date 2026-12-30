import '../../domain/entities/finance_transaction.dart';

class FinanceTransactionModel {
  const FinanceTransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.date,
    this.counterparty,
    this.category,
    this.description,
  });

  factory FinanceTransactionModel.fromJson(Map<String, dynamic> json) {
    final rawType = json['transaction_type'];
    if (rawType != 'income' && rawType != 'outcome') {
      throw const FormatException('Tipo de movimentação inválido.');
    }

    final rawDate = json['date'];
    if (rawDate is! String) {
      throw const FormatException('Data de movimentação inválida.');
    }

    return FinanceTransactionModel(
      id: _readString(json, 'id'),
      type: rawType == 'income'
          ? FinanceTransactionType.income
          : FinanceTransactionType.outcome,
      amount: _readString(json, 'amount'),
      date: DateTime.parse(rawDate),
      counterparty: json['counterparty'] as String?,
      category: json['category'] as String?,
      description: json['description'] as String?,
    );
  }

  final String id;
  final FinanceTransactionType type;
  final String amount;
  final DateTime date;
  final String? counterparty;
  final String? category;
  final String? description;

  FinanceTransaction toEntity() => FinanceTransaction(
    id: id,
    type: type,
    amount: amount,
    date: date,
    counterparty: counterparty,
    category: category,
    description: description,
  );

  static String _readString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Resposta de movimentação inválida: $key.');
    }
    return value;
  }
}
