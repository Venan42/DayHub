import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/plan.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';
import '../widgets/plan_dialogs.dart';

const _monthNames = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _changeMonth(int offset) {
    setState(() => _month = DateTime(_month.year, _month.month + offset));
  }

  @override
  Widget build(BuildContext context) {
    final PlanMonth period = (year: _month.year, month: _month.month);
    final state = ref.watch(planProvider(period));
    final plan = state.asData?.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PLANEJAMENTO'),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      floatingActionButton: plan == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showPlanItemDialog(context, planId: plan.id),
              icon: const Icon(Icons.add),
              label: const Text('Novo gasto'),
            ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            // Espaço extra para o botão flutuante não cobrir o último item.
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Mês anterior',
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Text(
                      '${_monthNames[_month.month - 1]} ${_month.year}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Próximo mês',
                    onPressed: () => _changeMonth(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...state.when(
                loading: () => const [
                  Center(child: CircularProgressIndicator()),
                ],
                error: (error, _) => [
                  Text(
                    financeErrorMessage(error),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () => ref.invalidate(planProvider(period)),
                    child: const Text('Tentar novamente'),
                  ),
                ],
                data: (data) => data == null
                    ? [
                        const Text(
                          'Nenhum plano para este mês.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: FilledButton.icon(
                            onPressed: () =>
                                showPlanDialog(context, period: period),
                            icon: const Icon(Icons.add),
                            label: const Text('Criar plano'),
                          ),
                        ),
                      ]
                    : _planContent(context, period, data),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _planContent(BuildContext context, PlanMonth period, Plan plan) {
    final textTheme = Theme.of(context).textTheme;
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('DISPONÍVEL PARA PLANEJAR', style: textTheme.labelMedium),
              Text(
                formatFinanceCurrency(plan.available),
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Renda esperada: '
                '${formatFinanceCurrency(plan.expectedAmount)}',
              ),
              Text(
                'Reserva (${100 - plan.essentialPercent - plan.personalPercent}%): '
                '${formatFinanceCurrency(plan.reserveAmount)}',
              ),
              Text('Já pago: ${formatFinanceCurrency(plan.paidTotal)}'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () =>
                        showPlanDialog(context, period: period, plan: plan),
                    child: const Text('Editar plano'),
                  ),
                  TextButton(
                    onPressed: () => showRemovePlanDialog(context, plan),
                    child: const Text('Excluir plano'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      for (final bucket in PlanBucket.values) ...[
        const SizedBox(height: 24),
        _BucketHeader(bucket: bucket, summary: plan.summaryOf(bucket)),
        for (final item in plan.items.where((item) => item.bucket == bucket))
          _PlanItemTile(planId: plan.id, item: item),
      ],
    ];
  }
}

class _BucketHeader extends StatelessWidget {
  const _BucketHeader({required this.bucket, required this.summary});

  final PlanBucket bucket;
  final BucketSummary summary;

  @override
  Widget build(BuildContext context) {
    final limit = double.tryParse(summary.limit) ?? 0;
    final planned = double.tryParse(summary.planned) ?? 0;
    final isOver = planned > limit;
    final color = isOver ? Theme.of(context).colorScheme.error : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          bucket.label.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: limit > 0
              ? (planned / limit).clamp(0.0, 1.0)
              : (isOver ? 1.0 : 0.0),
          color: color,
        ),
        const SizedBox(height: 4),
        Text(
          '${formatFinanceCurrency(summary.planned)} de '
          '${formatFinanceCurrency(summary.limit)} · '
          '${isOver ? 'acima do limite' : 'dentro do limite'}',
          style: TextStyle(color: color),
        ),
      ],
    );
  }
}

class _PlanItemTile extends StatelessWidget {
  const _PlanItemTile({required this.planId, required this.item});

  final String planId;
  final PlanItem item;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Checkbox(
        value: item.paid,
        semanticLabel: 'Pago: ${item.description}',
        onChanged: (_) => item.paid
            ? showUnpayItemDialog(context, item)
            : showPayItemDialog(context, item),
      ),
      title: Text(item.description),
      subtitle: Text(
        '${item.subscriptionId == null ? '' : 'Mensalidade · '}'
        '${formatFinanceCurrency(item.amount)}',
      ),
      // Item pago precisa ser desmarcado antes de editar ou excluir.
      trailing: item.paid
          ? Text(item.paidWithoutWallet ? 'Pago (fatura)' : 'Pago')
          : item.subscriptionId != null
          ? const Text('Mensalidade')
          : PopupMenuButton<bool>(
              tooltip: 'Opções do gasto',
              onSelected: (edit) => edit
                  ? showPlanItemDialog(context, planId: planId, item: item)
                  : showRemovePlanItemDialog(context, item),
              itemBuilder: (context) => const [
                PopupMenuItem(value: true, child: Text('Editar')),
                PopupMenuItem(value: false, child: Text('Excluir')),
              ],
            ),
    );
  }
}
