import '../../domain/entities/finance_summary.dart';
import '../../domain/entities/finance_subscription.dart';
import '../../domain/entities/finance_transaction.dart';
import '../../domain/entities/credit_card.dart';
import '../../domain/entities/piggy_bank.dart';
import '../../domain/entities/plan.dart';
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
  Future<Wallet> createWallet({
    required String name,
    required String balance,
    required String category,
    String? bank,
  }) async {
    final wallet = await _remoteDataSource.createWallet(
      name: name,
      balance: balance,
      category: category,
      bank: bank,
    );
    return wallet.toEntity();
  }

  @override
  Future<List<PiggyBank>> getPiggyBanks() async {
    final piggyBanks = await _remoteDataSource.getPiggyBanks();
    return piggyBanks.map((piggyBank) => piggyBank.toEntity()).toList();
  }

  @override
  Future<PiggyBank> createPiggyBank({
    required String name,
    required String stored,
    String? objective,
    DateTime? getUntil,
  }) async {
    final piggyBank = await _remoteDataSource.createPiggyBank(
      name: name,
      stored: stored,
      objective: objective,
      getUntil: getUntil,
    );
    return piggyBank.toEntity();
  }

  @override
  Future<void> addMoneyToPiggyBank({
    required String piggyBankId,
    required String walletId,
    required String amount,
  }) {
    return _remoteDataSource.addMoneyToPiggyBank(
      piggyBankId: piggyBankId,
      walletId: walletId,
      amount: amount,
    );
  }

  @override
  Future<List<FinanceSubscription>> getSubscriptions() async {
    final subscriptions = await _remoteDataSource.getSubscriptions();
    return subscriptions.map((item) => item.toEntity()).toList();
  }

  @override
  Future<FinanceSubscription> createSubscription({
    required String brandName,
    required String billingCycle,
    required String amount,
  }) async {
    final subscription = await _remoteDataSource.createSubscription(
      brandName: brandName,
      billingCycle: billingCycle,
      amount: amount,
    );
    return subscription.toEntity();
  }

  @override
  Future<List<CreditCard>> getCreditCards() async {
    final cards = await _remoteDataSource.getCreditCards();
    return cards.map((card) => card.toEntity()).toList();
  }

  @override
  Future<CreditCard> createCreditCard({
    required String name,
    required String bank,
    required String limit,
    required int closingDay,
    required int dueDay,
    required String lastFour,
    required DateTime expirationDate,
  }) async {
    final card = await _remoteDataSource.createCreditCard(
      name: name,
      bank: bank,
      limit: limit,
      closingDay: closingDay,
      dueDay: dueDay,
      lastFour: lastFour,
      expirationDate: expirationDate,
    );
    return card.toEntity();
  }

  @override
  Future<CreditCard> updateCreditCard({
    required String id,
    required String name,
    required String bank,
    required String limit,
    required int closingDay,
    required int dueDay,
    required String lastFour,
    required DateTime expirationDate,
  }) async {
    final card = await _remoteDataSource.updateCreditCard(
      id: id,
      name: name,
      bank: bank,
      limit: limit,
      closingDay: closingDay,
      dueDay: dueDay,
      lastFour: lastFour,
      expirationDate: expirationDate,
    );
    return card.toEntity();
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

  @override
  Future<Plan?> getPlan(int year, int month) =>
      _remoteDataSource.getPlan(year, month);

  @override
  Future<void> createPlan(int year, int month, String expectedAmount,
    int essentialPercent, int personalPercent) =>
      _remoteDataSource.createPlan(year, month, expectedAmount, essentialPercent, personalPercent);

  @override
  Future<void> updatePlan(String planId, String expectedAmount,
    int essentialPercent, int personalPercent) =>
      _remoteDataSource.updatePlan(planId, expectedAmount, essentialPercent, personalPercent);

  @override
  Future<void> removePlan(String planId) =>
      _remoteDataSource.removePlan(planId);

  @override
  Future<void> addPlanItem(String planId, {
    required String description,
    required String amount,
    required PlanBucket bucket,
  }) =>
      _remoteDataSource.addPlanItem(
        planId,
        description: description,
        amount: amount,
        bucket: bucket,
      );

  @override
  Future<void> updatePlanItem(String itemId, {
    required String description,
    required String amount,
    required PlanBucket bucket,
  }) =>
      _remoteDataSource.updatePlanItem(
        itemId,
        description: description,
        amount: amount,
        bucket: bucket,
      );

  @override
  Future<void> removePlanItem(String itemId) =>
      _remoteDataSource.removePlanItem(itemId);

  @override
  Future<void> payPlanItem(
    String itemId,
    String? walletId, {
    bool alreadyPaid = false,
  }) =>
      _remoteDataSource.payPlanItem(itemId, walletId, alreadyPaid: alreadyPaid);

  @override
  Future<void> unpayPlanItem(String itemId) =>
      _remoteDataSource.unpayPlanItem(itemId);
}
