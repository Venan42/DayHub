import '../../domain/entities/wallet.dart';

class WalletModel {
  const WalletModel({
    required this.id,
    required this.name,
    required this.balance,
    required this.category,
    this.bank,
  });

  factory WalletModel.fromJson(Map<String, dynamic> json) {
    return WalletModel(
      id: _readString(json, 'id'),
      name: _readString(json, 'name'),
      balance: _readString(json, 'balance'),
      category: _readString(json, 'category'),
      bank: json['bank'] as String?,
    );
  }

  final String id;
  final String name;
  final String balance;
  final String category;
  final String? bank;

  Wallet toEntity() => Wallet(
    id: id,
    name: name,
    balance: balance,
    category: category,
    bank: bank,
  );

  static String _readString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Resposta de carteira inválida: $key.');
    }
    return value;
  }
}
