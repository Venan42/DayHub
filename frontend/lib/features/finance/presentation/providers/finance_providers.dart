import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_mapper.dart';
import '../../../../core/network/dio_provider.dart';
import '../../data/datasources/finance_remote_data_source.dart';
import '../../data/repositories/finance_repository_impl.dart';
import '../../domain/entities/finance_summary.dart';
import '../../domain/entities/finance_subscription.dart';
import '../../domain/entities/finance_transaction.dart';
import '../../domain/entities/credit_card.dart';
import '../../domain/entities/piggy_bank.dart';
import '../../domain/entities/wallet.dart';
import '../../domain/entities/plan.dart';
import '../../domain/repositories/finance_repository.dart';

Future<T> financeRequest<T>(Future<T> Function() request) async {
  try {
    return await request();
  } on DioException catch (error, stackTrace) {
    Error.throwWithStackTrace(ErrorMapper.fromDioException(error), stackTrace);
  }
}

final financeRemoteDataSourceProvider = Provider<FinanceRemoteDataSource>((
  ref,
) {
  return FinanceRemoteDataSourceImpl(ref.watch(dioProvider));
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepositoryImpl(ref.watch(financeRemoteDataSourceProvider));
});

final financeSummaryProvider = FutureProvider<FinanceSummary>((ref) async {
  return financeRequest(
    () => ref.watch(financeRepositoryProvider).getSummary(),
  );
});

final financeTransactionsProvider = FutureProvider<List<FinanceTransaction>>((
  ref,
) {
  return financeRequest(
    () => ref.watch(financeRepositoryProvider).getTransactions(),
  );
});

final financeWalletsProvider = FutureProvider<List<Wallet>>((ref) {
  return financeRequest(
    () => ref.watch(financeRepositoryProvider).getWallets(),
  );
});

final financePiggyBanksProvider = FutureProvider<List<PiggyBank>>((ref) {
  return financeRequest(
    () => ref.watch(financeRepositoryProvider).getPiggyBanks(),
  );
});

final financeSubscriptionsProvider = FutureProvider<List<FinanceSubscription>>((
  ref,
) {
  return financeRequest(
    () => ref.watch(financeRepositoryProvider).getSubscriptions(),
  );
});

final financeCreditCardsProvider = FutureProvider<List<CreditCard>>((ref) {
  return financeRequest(
    () => ref.watch(financeRepositoryProvider).getCreditCards(),
  );
});

typedef PlanMonth = ({int year, int month});

final planProvider = FutureProvider.autoDispose.family<Plan?, PlanMonth>((
  ref,
  period,
) async {
  final repository = ref.watch(financeRepositoryProvider);
  final plan = await financeRequest(
    () => repository.getPlan(period.year, period.month),
  );
  if (plan == null) return null;

  final subscriptions = await ref.watch(financeSubscriptionsProvider.future);
  final monthlyTotal = subscriptions
      .where((sub) => sub.isActive && sub.billingCycle == 'monthly')
      .fold<double>(0, (sum, sub) => sum + (double.tryParse(sub.amount) ?? 0));

  if (monthlyTotal <= 0) return plan;

  final subscriptionItem = PlanItem(
    id: 'auto-monthly-subscriptions',
    description: 'Mensalidades',
    bucket: PlanBucket.personal,
    amount: monthlyTotal.toStringAsFixed(2),
    paid: false,
  );

  final currentPlanned = double.tryParse(plan.personal.planned) ?? 0;
  final currentAvailable = double.tryParse(plan.personal.available) ?? 0;

  return plan.copyWith(
    personal: plan.personal.copyWith(
      planned: (currentPlanned + monthlyTotal).toStringAsFixed(2),
      available: (currentAvailable - monthlyTotal).toStringAsFixed(2),
    ),
    items: [...plan.items, subscriptionItem],
  );
});
