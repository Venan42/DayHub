import '../../domain/entities/credit_card.dart';

class CreditCardModel {
  const CreditCardModel({
    required this.id,
    required this.name,
    required this.bank,
    required this.limit,
    required this.closingDay,
    required this.dueDay,
    required this.lastFour,
    required this.expirationDate,
  });

  factory CreditCardModel.fromJson(Map<String, dynamic> json) {
    final closingDay = json['closing_day'];
    final dueDay = json['due_day'];
    final rawExpiration = json['expiration_date'];
    if (closingDay is! int || dueDay is! int || rawExpiration is! String) {
      throw const FormatException('Resposta de cartão inválida.');
    }

    return CreditCardModel(
      id: _readString(json, 'id'),
      name: _readString(json, 'name'),
      bank: _readString(json, 'bank'),
      limit: _readString(json, 'limit'),
      closingDay: closingDay,
      dueDay: dueDay,
      lastFour: _readString(json, 'last_four'),
      expirationDate: DateTime.parse(rawExpiration),
    );
  }

  final String id;
  final String name;
  final String bank;
  final String limit;
  final int closingDay;
  final int dueDay;
  final String lastFour;
  final DateTime expirationDate;

  CreditCard toEntity() => CreditCard(
    id: id,
    name: name,
    bank: bank,
    limit: limit,
    closingDay: closingDay,
    dueDay: dueDay,
    lastFour: lastFour,
    expirationDate: expirationDate,
  );

  static String _readString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Resposta de cartão inválida: $key.');
    }
    return value;
  }
}
