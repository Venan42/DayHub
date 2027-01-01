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
  int? essentialPercent;
  int? personalPercent;

  @override
  Future<Plan?> getPlan(int year, int month) async => plan;

  @override
  Future<void> createPlan(
    int year,
    int month,
    String expectedAmount,
    int essentialPercent,
    int personalPercent,
  ) async {
    this.essentialPercent = essentialPercent;
    this.personalPercent = personalPercent;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Plan? plan, {_FakePlanRepository? repository}) => ProviderScope(
  overrides: [
    financeRepositoryProvider.overrideWithValue(
      repository ?? _FakePlanRepository(plan),
    ),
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

  testWidgets('converte gastos essenciais brutos em percentuais', (
    tester,
  ) async {
    final repository = _FakePlanRepository(null);
    await tester.pumpWidget(_app(null, repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Criar plano'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), '1000');
    await tester.enterText(find.byType(TextFormField).at(1), '400');

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repository.essentialPercent, 40);
    expect(repository.personalPercent, 35);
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
        {
          'id': 'i2',
          'description': 'Netflix',
          'bucket': 'personal',
          'amount': '19.99',
          'paid': false,
          'subscription_id': 's1',
        },
        {
          'id': 'i3',
          'description': 'YouTube',
          'bucket': 'personal',
          'amount': '24.99',
          'paid': true,
          'paid_without_wallet': true,
          'subscription_id': 's2',
        },
      ],
    });
    await tester.pumpWidget(_app(plan));
    await tester.pumpAndSettle();

    expect(find.text('Internet'), findsOneWidget);
    expect(find.textContaining('dentro do limite'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Netflix'), 200);
    expect(find.text('Netflix'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('YouTube'), 200);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Pago (fatura)'), findsOneWidget);
  });
}
