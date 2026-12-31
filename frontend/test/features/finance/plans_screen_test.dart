import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/finance/domain/entities/plan.dart';
import 'package:frontend/features/finance/domain/repositories/finance_repository.dart';
import 'package:frontend/features/finance/presentation/providers/finance_providers.dart';
import 'package:frontend/features/finance/presentation/screens/plans_screen.dart';
import 'package:material_ui/material_ui.dart';

class _FakePlanRepository implements FinanceRepository {
  _FakePlanRepository(this.plan);

  final Plan? plan;

  @override
  Future<Plan?> getPlan(int year, int month) async => plan;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Plan? plan) => ProviderScope(
  overrides: [
    financeRepositoryProvider.overrideWithValue(_FakePlanRepository(plan)),
  ],
  child: const MaterialApp(home: PlansScreen()),
);

Map<String, dynamic> _bucket(String limit, String planned) => {
  'limit': limit,
  'planned': planned,
  'paid': '0',
  'available': '0',
};

void main() {
  testWidgets('oferece criar o plano quando o mês está vazio', (tester) async {
    await tester.pumpWidget(_app(null));
    await tester.pumpAndSettle();

    expect(find.text('Criar plano'), findsOneWidget);
    expect(find.text('Novo gasto'), findsNothing);
  });

  testWidgets('mostra os gastos e os limites do plano', (tester) async {
    final plan = Plan.fromJson({
      'id': 'p1',
      'expected_amount': '500.00',
      'paid_total': '0',
      'available': '369.50',
      'reserve_amount': '100.00',
      'essential': _bucket('250.00', '30.50'),
      'personal': _bucket('150.00', '0'),
      'items': [
        {
          'id': 'i1',
          'description': 'Internet',
          'bucket': 'essential',
          'amount': '30.50',
          'paid': false,
        },
      ],
    });
    await tester.pumpWidget(_app(plan));
    await tester.pumpAndSettle();

    expect(find.text('Internet'), findsOneWidget);
    expect(find.textContaining('dentro do limite'), findsWidgets);
    expect(find.byType(Checkbox), findsOneWidget);
  });
}
