import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/failure.dart';
import '../../domain/entities/plan.dart';
import '../../domain/entities/wallet.dart';
import '../../domain/repositories/finance_repository.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';

/// Mensagens da API que o usuário pode encontrar no planejamento.
const _apiMessages = {
  'A plan for this month already exists': 'Já existe um plano para este mês.',
  'Unpay all items before removing the plan':
      'Desmarque os itens pagos antes de excluir o plano.',
  'Plan item has already been paid': 'Este item já foi pago.',
  'Plan item is not paid': 'Este item não está pago.',
  'The selected wallet does not have enough money':
      'A carteira não tem saldo suficiente.',
};

String? _validateMoney(String? value, {required bool allowZero}) {
  final text = normalizeFinanceAmount(value ?? '');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
    return 'Use um valor com até duas casas decimais.';
  }
  return allowZero
      ? validateNonnegativeFinanceAmount(text)
      : validateFinanceAmount(text);
}

/// Diálogo que só fecha quando a operação dá certo.
class _ActionDialog extends ConsumerStatefulWidget {
  const _ActionDialog({
    required this.title,
    required this.onConfirm,
    required this.builder,
    this.confirmLabel = 'Salvar',
  });

  final String title;
  final String confirmLabel;
  final Future<void> Function(FinanceRepository repository) onConfirm;
  final Widget Function(BuildContext context, WidgetRef ref) builder;

  @override
  ConsumerState<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends ConsumerState<_ActionDialog> {
  final _formKey = GlobalKey<FormState>();
  String? _error;
  bool _isSaving = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final repository = ref.read(financeRepositoryProvider);
      await financeRequest(() => widget.onConfirm(repository));
      if (!mounted) return;
      // Pagamentos mexem em carteiras, saldo e movimentações.
      ref.invalidate(planProvider);
      ref.invalidate(financeWalletsProvider);
      ref.invalidate(financeSummaryProvider);
      ref.invalidate(financeTransactionsProvider);
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _error = error is Failure
            ? _apiMessages[error.message] ?? error.message
            : financeErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                widget.builder(context, ref),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(_isSaving ? 'Aguarde...' : widget.confirmLabel),
        ),
      ],
    );
  }
}

Future<void> _show(BuildContext context, Widget dialog) =>
    showDialog<void>(context: context, builder: (_) => dialog);

Future<void> showPlanDialog(
  BuildContext context, {
  required PlanMonth period,
  Plan? plan,
}) {
  var amount = plan?.expectedAmount ?? '';
  var essential = '${plan?.essentialPercent ?? 50}';
  var personal = '${plan?.personalPercent ?? 30}';

  String? validatePercent(String? value) {
    final n = int.tryParse(value ?? '');
    if (n == null || n < 0 || n > 100) return 'Use um número de 0 a 100';
    final total =
        (int.tryParse(essential) ?? 0) + (int.tryParse(personal) ?? 0);
    return total > 100 ? 'A soma não pode passar de 100%' : null;
  }

  return _show(
    context,
    _ActionDialog(
      title: plan == null ? 'Criar plano' : 'Editar plano',
      onConfirm: (repository) {
        final value = normalizeFinanceAmount(amount);
        final e = int.parse(essential);
        final p = int.parse(personal);
        return plan == null
            ? repository.createPlan(period.year, period.month, value, e, p)
            : repository.updatePlan(plan.id, value, e, p);
      },
      builder: (context, ref) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: amount,
            autofocus: true,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration:
                const InputDecoration(labelText: 'Renda esperada no mês'),
            validator: (value) => _validateMoney(value, allowZero: true),
            onChanged: (value) => amount = value,
          ),
          TextFormField(
            initialValue: essential,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Essencial (%)'),
            validator: validatePercent,
            onChanged: (value) => essential = value,
          ),
          TextFormField(
            initialValue: personal,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Pessoal (%)',
              helperText: 'O restante vai para a reserva',
            ),
            validator: validatePercent,
            onChanged: (value) => personal = value,
          ),
        ],
      ),
    ),
  );
}

Future<void> showPlanItemDialog(
  BuildContext context, {
  required String planId,
  PlanItem? item,
}) {
  var description = item?.description ?? '';
  var amount = item?.amount ?? '';
  var bucket = item?.bucket ?? PlanBucket.essential;
  return _show(
    context,
    _ActionDialog(
      title: item == null ? 'Novo gasto' : 'Editar gasto',
      onConfirm: (repository) => item == null
          ? repository.addPlanItem(
              planId,
              description: description.trim(),
              amount: normalizeFinanceAmount(amount),
              bucket: bucket,
            )
          : repository.updatePlanItem(
              item.id,
              description: description.trim(),
              amount: normalizeFinanceAmount(amount),
              bucket: bucket,
            ),
      builder: (context, ref) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            initialValue: description,
            autofocus: true,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Descrição'),
            validator: (value) => (value ?? '').trim().isEmpty
                ? 'Informe uma descrição.'
                : null,
            onChanged: (value) => description = value,
          ),
          TextFormField(
            initialValue: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Valor'),
            validator: (value) => _validateMoney(value, allowZero: false),
            onChanged: (value) => amount = value,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<PlanBucket>(
            initialValue: bucket,
            decoration: const InputDecoration(labelText: 'Grupo'),
            items: [
              for (final value in PlanBucket.values)
                DropdownMenuItem(value: value, child: Text(value.label)),
            ],
            onChanged: (value) => bucket = value ?? bucket,
          ),
        ],
      ),
    ),
  );
}

Future<void> showPayItemDialog(BuildContext context, PlanItem item) {
  String? walletId;
  return _show(
    context,
    _ActionDialog(
      title: 'Pagar ${item.description}',
      confirmLabel: 'Pagar',
      // O seletor valida a escolha, então walletId existe neste ponto.
      onConfirm: (repository) => repository.payPlanItem(item.id, walletId!),
      builder: (context, ref) => ref
          .watch(financeWalletsProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Text(financeErrorMessage(error)),
            data: (List<Wallet> wallets) {
              if (wallets.isEmpty) {
                return const Text('Cadastre uma carteira antes de pagar.');
              }
              // Sugere a carteira do grupo, quando ela existe.
              for (final wallet in wallets) {
                if (wallet.name == item.bucket.walletName) {
                  walletId ??= wallet.id;
                }
              }
              return DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: walletId,
                decoration: const InputDecoration(labelText: 'Carteira'),
                items: [
                  for (final wallet in wallets)
                    DropdownMenuItem(
                      value: wallet.id,
                      child: Text(
                        '${wallet.name} · '
                        '${formatFinanceCurrency(wallet.balance)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                validator: (value) =>
                    value == null ? 'Escolha uma carteira.' : null,
                onChanged: (value) => walletId = value,
              );
            },
          ),
    ),
  );
}

Future<void> showUnpayItemDialog(BuildContext context, PlanItem item) => _show(
  context,
  _ActionDialog(
    title: 'Desfazer pagamento?',
    confirmLabel: 'Desfazer',
    onConfirm: (repository) => repository.unpayPlanItem(item.id),
    builder: (context, ref) => Text(
      'A saída de "${item.description}" será apagada e o valor volta '
      'para a carteira.',
    ),
  ),
);

Future<void> showRemovePlanItemDialog(BuildContext context, PlanItem item) =>
    _show(
      context,
      _ActionDialog(
        title: 'Excluir gasto?',
        confirmLabel: 'Excluir',
        onConfirm: (repository) => repository.removePlanItem(item.id),
        builder: (context, ref) => Text(item.description),
      ),
    );

Future<void> showRemovePlanDialog(BuildContext context, Plan plan) => _show(
  context,
  _ActionDialog(
    title: 'Excluir plano?',
    confirmLabel: 'Excluir',
    onConfirm: (repository) => repository.removePlan(plan.id),
    builder: (context, ref) =>
        const Text('O plano e todos os gastos dele serão excluídos.'),
  ),
);