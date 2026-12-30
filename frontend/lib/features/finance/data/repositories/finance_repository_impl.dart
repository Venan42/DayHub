import '../../domain/entities/finance_summary.dart';
import '../../domain/entities/finance_transaction.dart';
import '../../domain/entities/wallet.dart';
import '../../domain/repositories/finance_repository.dart';
import '../datasources/finance_remote_data_source.dart';

class FinanceRepositoryImpl implements FinanceRepository {
  const FinanceRepositoryImpl(this._remoteDataSource);

  final FinanceRemoteDataSource _remoteDataSource;

  @override
  Future<FinanceSummary> getSummary() async {
    final summary = await _remoteDataSource.getSummary();
    return summary.toEntity();
  }

  @override
  Future<List<FinanceTransaction>> getTransactions() async {
    final transactions = await _remoteDataSource.getTransactions();
    return transactions.map((transaction) => transaction.toEntity()).toList();
  }

  @override
  Future<List<Wallet>> getWallets() async {
    final wallets = await _remoteDataSource.getWallets();
    return wallets.map((wallet) => wallet.toEntity()).toList();
  }

  @override
  Future<void> addMoney({
    required String walletId,
    required String amount,
    required String moneyFrom,
    String? category,
    String? description,
  }) {
    return _remoteDataSource.addMoney(
      walletId: walletId,
      amount: amount,
      moneyFrom: moneyFrom,
      category: category,
      description: description,
    );
  }

  @override
  Future<void> subtractMoney({
    required String walletId,
    required String amount,
    String? moneyTo,
    String? category,
    String? description,
  }) {
    return _remoteDataSource.subtractMoney(
      walletId: walletId,
      amount: amount,
      moneyTo: moneyTo,
      category: category,
      description: description,
    );
  }

  @override
  Future<void> separateIncome({
    required String amount,
    required String moneyFrom,
    String? category,
    String? bank,
  }) {
    return _remoteDataSource.separateIncome(
      amount: amount,
      moneyFrom: moneyFrom,
      category: category,
      bank: bank,
    );
  }
}
