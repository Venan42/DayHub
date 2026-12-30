import '../entities/finance_summary.dart';
import '../entities/finance_transaction.dart';
import '../entities/wallet.dart';

abstract interface class FinanceRepository {
  Future<FinanceSummary> getSummary();

  Future<List<FinanceTransaction>> getTransactions();

  Future<List<Wallet>> getWallets();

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
