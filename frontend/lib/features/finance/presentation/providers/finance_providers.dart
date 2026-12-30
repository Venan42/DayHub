import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/finance_remote_data_source.dart';
import '../../domain/entities/finance_summary.dart';

final financeRemoteDataSourceProvider = Provider<FinanceRemoteDataSource>((
  ref,
) {
  return FinanceRemoteDataSourceImpl(
    ref.watch(dioProvider),
    ref.watch(secureStorageProvider),
  );
});

final financeSummaryProvider = FutureProvider<FinanceSummary>((ref) {
  return ref.watch(financeRemoteDataSourceProvider).getSummary();
});
