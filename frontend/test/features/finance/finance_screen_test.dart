import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/finance/domain/entities/finance_summary.dart';
import 'package:frontend/features/finance/domain/repositories/finance_repository.dart';
import 'package:frontend/features/finance/presentation/providers/finance_providers.dart';
import 'package:frontend/features/finance/presentation/screens/finance_screen.dart';
import 'package:frontend/features/finance/presentation/screens/finance_section_screen.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'summary displays totals and shortcuts stay under finance routes',
    (tester) async {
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
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('R\$ 12.345,67'), findsOneWidget);
      expect(find.text('R\$ 19,99'), findsOneWidget);
      expect(find.text('R\$ 239,88'), findsOneWidget);

      for (final section in ['Carteiras', 'Cofrinhos', 'Cartões']) {
        final shortcut = find.text(section);
        await tester.ensureVisible(shortcut);
        await tester.tap(shortcut);
        await tester.pumpAndSettle();
        expect(
          find.text(
            'A área de $section será disponibilizada em uma próxima etapa.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Voltar ao resumo financeiro'));
        await tester.pumpAndSettle();
        expect(find.text('Seu dinheiro, organizado.'), findsOneWidget);
      }
    },
  );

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
}

GoRouter _financeRouter() {
  return GoRouter(
    initialLocation: '/finance',
    routes: [
      GoRoute(
        path: '/finance',
        builder: (context, state) => const FinanceScreen(),
      ),
      GoRoute(
        path: '/finance/wallets',
        builder: (context, state) => const FinanceSectionScreen(
          title: 'Carteiras',
          icon: Icons.account_balance_wallet_outlined,
        ),
      ),
      GoRoute(
        path: '/finance/piggy-banks',
        builder: (context, state) => const FinanceSectionScreen(
          title: 'Cofrinhos',
          icon: Icons.savings_outlined,
        ),
      ),
      GoRoute(
        path: '/finance/credit-cards',
        builder: (context, state) => const FinanceSectionScreen(
          title: 'Cartões',
          icon: Icons.credit_card_outlined,
        ),
      ),
    ],
  );
}
