import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/errors/failure.dart';
import '../models/finance_transaction_model.dart';
import '../models/finance_summary_model.dart';
import '../models/finance_subscription_model.dart';
import '../models/wallet_model.dart';
import '../models/piggy_bank_model.dart';

abstract interface class FinanceRemoteDataSource {
  Future<FinanceSummaryModel> getSummary();

  Future<List<FinanceTransactionModel>> getTransactions();

  Future<List<WalletModel>> getWallets();

  Future<WalletModel> createWallet({
    required String name,
    required String balance,
    required String category,
    String? bank,
  });

  Future<List<PiggyBankModel>> getPiggyBanks();

  Future<PiggyBankModel> createPiggyBank({
    required String name,
    required String stored,
    String? objective,
    DateTime? getUntil,
  });

  Future<void> addMoneyToPiggyBank({
    required String piggyBankId,
    required String walletId,
    required String amount,
  });

  Future<List<FinanceSubscriptionModel>> getSubscriptions();

  Future<FinanceSubscriptionModel> createSubscription({
    required String brandName,
    required String billingCycle,
    required String amount,
  });

  Future<void> addMoney({
    required String walletId,
    required String amount,
    required String moneyFrom,
    String? category,
    String? description,
  });

  Future<void> subtractMoney({
    required String walletId,
    required String amount,
    String? moneyTo,
    String? category,
    String? description,
  });

  Future<void> separateIncome({
    required String amount,
    required String moneyFrom,
    String? category,
    String? bank,
  });
}

class FinanceRemoteDataSourceImpl implements FinanceRemoteDataSource {
  FinanceRemoteDataSourceImpl(this._dio, this._storage);

  static const _tokenKey = 'jwt_token';

  final Dio _dio;
  final FlutterSecureStorage _storage;

  Future<Options> _authorizedOptions() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) {
      throw const UnauthorizedFailure(
        'Sua sessão não está disponível. Entre novamente.',
      );
    }
    return Options(headers: {'Authorization': 'Bearer $token'});
  }

  @override
  Future<FinanceSummaryModel> getSummary() async {
    final options = await _authorizedOptions();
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

  @override
  Future<List<FinanceTransactionModel>> getTransactions() async {
    final response = await _dio.get(
      '/finance/transactions',
      options: await _authorizedOptions(),
    );
    return _parseList(response.data, FinanceTransactionModel.fromJson);
  }

  @override
  Future<List<WalletModel>> getWallets() async {
    final response = await _dio.get(
      '/finance/wallets',
      options: await _authorizedOptions(),
    );
    return _parseList(response.data, WalletModel.fromJson);
  }

  @override
  Future<WalletModel> createWallet({
    required String name,
    required String balance,
    required String category,
    String? bank,
  }) async {
    final response = await _dio.post(
      '/finance/create-wallet',
      options: await _authorizedOptions(),
      data: {
        'name': name,
        'balance': balance,
        'category': category,
        if (bank != null && bank.isNotEmpty) 'bank': bank,
      },
    );
    return WalletModel.fromJson(_parseObject(response.data));
  }

  @override
  Future<List<PiggyBankModel>> getPiggyBanks() async {
    final response = await _dio.get(
      '/finance/piggy-banks',
      options: await _authorizedOptions(),
    );
    return _parseList(response.data, PiggyBankModel.fromJson);
  }

  @override
  Future<PiggyBankModel> createPiggyBank({
    required String name,
    required String stored,
    String? objective,
    DateTime? getUntil,
  }) async {
    final response = await _dio.post(
      '/finance/piggy-banks',
      options: await _authorizedOptions(),
      data: {
        'name': name,
        'stored': stored,
        if (objective != null && objective.isNotEmpty) 'objective': objective,
        if (getUntil != null) 'get_until': getUntil.toUtc().toIso8601String(),
      },
    );
    return PiggyBankModel.fromJson(_parseObject(response.data));
  }

  @override
  Future<void> addMoneyToPiggyBank({
    required String piggyBankId,
    required String walletId,
    required String amount,
  }) async {
    await _dio.post(
      '/finance/add-money-to-piggy-bank',
      options: await _authorizedOptions(),
      data: {
        'piggy_bank_id': piggyBankId,
        'wallet_id': walletId,
        'amount': amount,
      },
    );
  }

  @override
  Future<List<FinanceSubscriptionModel>> getSubscriptions() async {
    final response = await _dio.get(
      '/finance/subscriptions',
      options: await _authorizedOptions(),
    );
    return _parseList(response.data, FinanceSubscriptionModel.fromJson);
  }

  @override
  Future<FinanceSubscriptionModel> createSubscription({
    required String brandName,
    required String billingCycle,
    required String amount,
  }) async {
    final response = await _dio.post(
      '/finance/subscriptions',
      options: await _authorizedOptions(),
      data: {
        'brand_name': brandName,
        'billing_cycle': billingCycle,
        'amount': amount,
        'date_assigned': DateTime.now().toUtc().toIso8601String(),
        'is_active': true,
      },
    );
    return FinanceSubscriptionModel.fromJson(_parseObject(response.data));
  }

  @override
  Future<void> addMoney({
    required String walletId,
    required String amount,
    required String moneyFrom,
    String? category,
    String? description,
  }) async {
    await _dio.post(
      '/finance/add-money',
      options: await _authorizedOptions(),
      data: {
        'wallet_id': walletId,
        'amount': amount,
        'money_from': moneyFrom,
        if (category != null && category.isNotEmpty) 'category': category,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
  }

  @override
  Future<void> subtractMoney({
    required String walletId,
    required String amount,
    String? moneyTo,
    String? category,
    String? description,
  }) async {
    await _dio.post(
      '/finance/sub-money',
      options: await _authorizedOptions(),
      data: {
        'wallet_id': walletId,
        'amount': amount,
        if (moneyTo != null && moneyTo.isNotEmpty) 'money_to': moneyTo,
        if (category != null && category.isNotEmpty) 'category': category,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
  }

  @override
  Future<void> separateIncome({
    required String amount,
    required String moneyFrom,
    String? category,
    String? bank,
  }) async {
    await _dio.post(
      '/finance/separate-incomes',
      options: await _authorizedOptions(),
      data: {
        'amount': amount,
        'money_from': moneyFrom,
        if (category != null && category.isNotEmpty) 'category': category,
        if (bank != null && bank.isNotEmpty) 'bank': bank,
      },
    );
  }

  List<T> _parseList<T>(
    dynamic data,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (data is! List) {
      throw const FormatException('A API retornou uma lista inválida.');
    }
    return data.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('A API retornou um item inválido.');
      }
      return fromJson(item);
    }).toList();
  }

  Map<String, dynamic> _parseObject(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('A API retornou um objeto inválido.');
    }
    return data;
  }
}
