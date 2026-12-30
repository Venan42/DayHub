import '../../domain/entities/finance_summary.dart';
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
}
