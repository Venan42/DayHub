import '../../domain/entities/piggy_bank.dart';

class PiggyBankModel {
  const PiggyBankModel({
    required this.id,
    required this.name,
    required this.stored,
    this.objective,
    this.getUntil,
  });

  factory PiggyBankModel.fromJson(Map<String, dynamic> json) {
    final rawGetUntil = json['get_until'];
    if (rawGetUntil != null && rawGetUntil is! String) {
      throw const FormatException('Data da meta inválida.');
    }

    return PiggyBankModel(
      id: _readString(json, 'id'),
      name: _readString(json, 'name'),
      stored: _readString(json, 'stored'),
      objective: json['objective'] as String?,
      getUntil: rawGetUntil == null
          ? null
          : DateTime.parse(rawGetUntil as String),
    );
  }

  final String id;
  final String name;
  final String stored;
  final String? objective;
  final DateTime? getUntil;

  PiggyBank toEntity() => PiggyBank(
    id: id,
    name: name,
    stored: stored,
    objective: objective,
    getUntil: getUntil,
  );

  static String _readString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Resposta de cofrinho inválida: $key.');
    }
    return value;
  }
}
