import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/errors/failure.dart';
import '../models/finance_summary_model.dart';

abstract interface class FinanceRemoteDataSource {
  Future<FinanceSummaryModel> getSummary();
}

class FinanceRemoteDataSourceImpl implements FinanceRemoteDataSource {
  FinanceRemoteDataSourceImpl(this._dio, this._storage);

  static const _tokenKey = 'jwt_token';

  final Dio _dio;
  final FlutterSecureStorage _storage;

  @override
  Future<FinanceSummaryModel> getSummary() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) {
      throw const UnauthorizedFailure(
        'Sua sessão não está disponível. Entre novamente.',
      );
    }

    final options = Options(headers: {'Authorization': 'Bearer $token'});
    final responses = await Future.wait([
      _dio.get('/finance/total-money', options: options),
      _dio.get('/finance/monthly-subscriptions', options: options),
      _dio.get('/finance/yearly-subscriptions', options: options),
    ]);

    return FinanceSummaryModel.fromJson({
      'total_balance': responses[0].data,
      'monthly_subscription_cost': responses[1].data,
      'yearly_subscription_cost': responses[2].data,
    });
  }
}
