import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/finance/domain/entities/finance_summary.dart';
import 'package:frontend/features/finance/domain/entities/finance_transaction.dart';
import 'package:frontend/features/finance/domain/repositories/finance_repository.dart';
import 'package:frontend/features/finance/presentation/providers/finance_providers.dart';
import 'package:frontend/features/finance/presentation/screens/finance_screen.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('summary and recent movements display API values', (
    tester,
  ) async {
    final router = _financeRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeSummaryProvider.overrideWith(
            (ref) async => const FinanceSummary(
              totalBalance: '12345.67',
              monthlySubscriptionCost: '19.99',
              yearlySubscriptionCost: '239.88',
            ),
          ),
          financeTransactionsProvider.overrideWith(
            (ref) async => [
              FinanceTransaction(
                id: 'income-1',
                type: FinanceTransactionType.income,
                amount: '250.00',
                date: DateTime(2026, 12, 1),
                counterparty: 'Salário',
                category: 'Trabalho',
              ),
              FinanceTransaction(
                id: 'outcome-1',
                type: FinanceTransactionType.outcome,
                amount: '12.50',
                date: DateTime(2026, 12, 2),
                counterparty: 'Café',
                category: 'Alimentação',
              ),
            ],
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('R\$ 12.345,67'), findsOneWidget);
    expect(find.text('R\$ 19,99'), findsOneWidget);
    expect(find.text('R\$ 239,88'), findsOneWidget);
    expect(find.text('R\$ 250,00'), findsOneWidget);
    expect(find.text('R\$ 12,50'), findsOneWidget);
    expect(find.text('Salário'), findsOneWidget);
    expect(find.text('Café'), findsOneWidget);
    expect(find.text('Entrada'), findsOneWidget);
    expect(find.text('Separar renda'), findsOneWidget);
  });

  testWidgets('summary provider exposes a loading state until data arrives', (
    tester,
  ) async {
    final router = _financeRouter();
    addTearDown(router.dispose);
    final completer = Completer<FinanceSummary>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeSummaryProvider.overrideWith((ref) => completer.future),
          financeTransactionsProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(
      const FinanceSummary(
        totalBalance: '100.00',
        monthlySubscriptionCost: '10.00',
        yearlySubscriptionCost: '120.00',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('R\$ 100,00'), findsOneWidget);
  });

  testWidgets('summary provider exposes mapped errors with retry action', (
    tester,
  ) async {
    final router = _financeRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(
            _FailingFinanceRepository(),
          ),
          financeTransactionsProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Não foi possível conectar ao servidor.'), findsOneWidget);
    expect(find.text('Tentar novamente'), findsOneWidget);
  });
}

class _FailingFinanceRepository implements FinanceRepository {
  @override
  Future<FinanceSummary> getSummary() async {
    throw DioException(
      requestOptions: RequestOptions(path: '/finance/total-money'),
      type: DioExceptionType.connectionError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GoRouter _financeRouter() {
  return GoRouter(
    initialLocation: '/finance',
    routes: [
      GoRoute(
        path: '/finance',
        builder: (context, state) => const FinanceScreen(),
      ),
    ],
  );
}
