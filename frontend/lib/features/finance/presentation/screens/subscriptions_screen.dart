import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/finance_subscription.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';

class SubscriptionsScreen extends ConsumerWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscriptions = ref.watch(financeSubscriptionsProvider);
    final summary = ref.watch(financeSummaryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('ASSINATURAS'),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          summary.when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Text(financeErrorMessage(error)),
            data: (data) => Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _SubscriptionTotal(
                  label: 'TOTAL MENSAL',
                  amount: formatFinanceCurrency(data.monthlySubscriptionCost),
                ),
                _SubscriptionTotal(
                  label: 'TOTAL ANUAL',
                  amount: formatFinanceCurrency(data.yearlySubscriptionCost),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          subscriptions.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => _SubscriptionsError(
              message: financeErrorMessage(error),
              onRetry: () => ref.invalidate(financeSubscriptionsProvider),
            ),
            data: (items) => items.isEmpty
                ? const Center(child: Text('Cadastre sua primeira assinatura.'))
                : Column(
                    children: [
                      for (final item in items)
                        _SubscriptionCard(subscription: item),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCreateSubscriptionDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Nova assinatura'),
      ),
    );
  }
}

class _SubscriptionTotal extends StatelessWidget {
  const _SubscriptionTotal({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 6),
            Text(amount, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({required this.subscription});

  final FinanceSubscription subscription;

  @override
  Widget build(BuildContext context) {
    final billingCycle = subscription.billingCycle == 'monthly'
        ? 'Mensal'
        : 'Anual';
    return Card(
      child: ListTile(
        leading: const Icon(Icons.autorenew),
        title: Text(subscription.brandName),
        subtitle: Text(
          '$billingCycle · '
          '${subscription.isActive ? 'Ativa' : 'Inativa'}',
        ),
        trailing: Text(
          formatFinanceCurrency(subscription.amount),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}

Future<void> showCreateSubscriptionDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _CreateSubscriptionDialog(),
  );
}

class _CreateSubscriptionDialog extends ConsumerStatefulWidget {
  const _CreateSubscriptionDialog();

  @override
  ConsumerState<_CreateSubscriptionDialog> createState() =>
      _CreateSubscriptionDialogState();
}

class _CreateSubscriptionDialogState
    extends ConsumerState<_CreateSubscriptionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _brandController = TextEditingController();
  final _amountController = TextEditingController();
  String _billingCycle = 'monthly';
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _brandController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nova assinatura'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              TextFormField(
                controller: _brandController,
                decoration: const InputDecoration(labelText: 'Serviço'),
                validator: (value) => value == null || value.trim().length < 2
                    ? 'Informe o nome do serviço.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountController,
                decoration: const InputDecoration(labelText: 'Valor'),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: validateFinanceAmount,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _billingCycle,
                decoration: const InputDecoration(labelText: 'Cobrança'),
                items: const [
                  DropdownMenuItem(value: 'monthly', child: Text('Mensal')),
                  DropdownMenuItem(value: 'yearly', child: Text('Anual')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _billingCycle = value);
                },
              ),
            ],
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
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Cadastrar'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _error = null;
      _isSaving = true;
    });

    try {
      await financeRequest(
        () => ref
            .read(financeRepositoryProvider)
            .createSubscription(
              brandName: _brandController.text.trim(),
              billingCycle: _billingCycle,
              amount: normalizeFinanceAmount(_amountController.text),
            ),
      );
      ref
        ..invalidate(financeSubscriptionsProvider)
        ..invalidate(financeSummaryProvider)
        ..invalidate(planProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = financeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _SubscriptionsError extends StatelessWidget {
  const _SubscriptionsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          TextButton(onPressed: onRetry, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }
}
