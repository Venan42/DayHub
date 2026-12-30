import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/entities/finance_summary.dart';

abstract interface class FinanceRemoteDataSource {
  Future<FinanceSummary> getSummary();
}

class FinanceRemoteDataSourceImpl implements FinanceRemoteDataSource {
  FinanceRemoteDataSourceImpl(this._dio, this._storage);

  static const _tokenKey = 'jwt_token';

  final Dio _dio;
  final FlutterSecureStorage _storage;

  @override
  Future<FinanceSummary> getSummary() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) {
      throw StateError('Nenhum token de autenticação encontrado.');
    }

    final options = Options(headers: {'Authorization': 'Bearer $token'});
    final responses = await Future.wait([
      _dio.get('/finance/total-money', options: options),
      _dio.get('/finance/monthly-subscriptions', options: options),
      _dio.get('/finance/yearly-subscriptions', options: options),
    ]);

    return FinanceSummary(
      totalBalance: _totalFromResponse(responses[0].data),
      monthlySubscriptionCost: _totalFromResponse(responses[1].data),
      yearlySubscriptionCost: _totalFromResponse(responses[2].data),
    );
  }

  String _totalFromResponse(dynamic data) {
    if (data is! Map<String, dynamic> || data['total_money'] is! String) {
      throw const FormatException('Resposta financeira inválida.');
    }
    return data['total_money'] as String;
  }
}
