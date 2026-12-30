import '../entities/finance_summary.dart';
import '../entities/finance_subscription.dart';
import '../entities/finance_transaction.dart';
import '../entities/piggy_bank.dart';
import '../entities/wallet.dart';

abstract interface class FinanceRepository {
  Future<FinanceSummary> getSummary();

  Future<List<FinanceTransaction>> getTransactions();

  Future<List<Wallet>> getWallets();

  Future<Wallet> createWallet({
    required String name,
    required String balance,
    required String category,
    String? bank,
  });

  Future<List<PiggyBank>> getPiggyBanks();

  Future<PiggyBank> createPiggyBank({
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

  Future<List<FinanceSubscription>> getSubscriptions();

  Future<FinanceSubscription> createSubscription({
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
