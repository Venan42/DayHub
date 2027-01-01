import '../entities/finance_summary.dart';
import '../entities/finance_subscription.dart';
import '../entities/finance_transaction.dart';
import '../entities/credit_card.dart';
import '../entities/piggy_bank.dart';
import '../entities/plan.dart';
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

  Future<List<CreditCard>> getCreditCards();

  Future<CreditCard> createCreditCard({
    required String name,
    required String bank,
    required String limit,
    required int closingDay,
    required int dueDay,
    required String lastFour,
    required DateTime expirationDate,
  });

  Future<CreditCard> updateCreditCard({
    required String id,
    required String name,
    required String bank,
    required String limit,
    required int closingDay,
    required int dueDay,
    required String lastFour,
    required DateTime expirationDate,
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

  Future<Plan?> getPlan(int year, int month);

  Future<void> createPlan(
    int year,
    int month,
    String expectedAmount,
    int essentialPercent,
    int personalPercent,
  );

  Future<void> updatePlan(
    String planId,
    String expectedAmount,
    int essentialPercent,
    int personalPercent,
  );

  Future<void> removePlan(String planId);

  Future<void> addPlanItem(
    String planId, {
    required String description,
    required String amount,
    required PlanBucket bucket,
  });

  Future<void> updatePlanItem(
    String itemId, {
    required String description,
    required String amount,
    required PlanBucket bucket,
  });

  Future<void> removePlanItem(String itemId);

  Future<void> payPlanItem(
    String itemId,
    String? walletId, {
    bool alreadyPaid = false,
  });

  Future<void> unpayPlanItem(String itemId);
}
