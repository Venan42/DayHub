import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_mapper.dart';
import '../../../../core/providers/core_providers.dart';
import '../../data/datasources/finance_remote_data_source.dart';
import '../../data/repositories/finance_repository_impl.dart';
import '../../domain/entities/finance_summary.dart';
import '../../domain/repositories/finance_repository.dart';

final financeRemoteDataSourceProvider = Provider<FinanceRemoteDataSource>((
  ref,
) {
  return FinanceRemoteDataSourceImpl(
    ref.watch(dioProvider),
    ref.watch(secureStorageProvider),
  );
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepositoryImpl(ref.watch(financeRemoteDataSourceProvider));
});

final financeSummaryProvider = FutureProvider<FinanceSummary>((ref) async {
  try {
    return await ref.watch(financeRepositoryProvider).getSummary();
  } on DioException catch (error, stackTrace) {
    Error.throwWithStackTrace(ErrorMapper.fromDioException(error), stackTrace);
  }
});
