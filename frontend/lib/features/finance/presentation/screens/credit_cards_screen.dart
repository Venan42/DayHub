import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/credit_card.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';

class CreditCardsScreen extends ConsumerWidget {
  const CreditCardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cards = ref.watch(financeCreditCardsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('CARTÕES'),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: cards.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _CreditCardsError(
          message: financeErrorMessage(error),
          onRetry: () => ref.invalidate(financeCreditCardsProvider),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text('Cadastre seu primeiro cartão para começar.'),
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  for (final card in items)
                    _CreditCardTile(
                      card: card,
                      onEdit: () =>
                          showCreditCardFormDialog(context, card: card),
                    ),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCreditCardFormDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Novo cartão'),
      ),
    );
  }
}

class _CreditCardTile extends StatelessWidget {
  const _CreditCardTile({required this.card, required this.onEdit});

  final CreditCard card;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.credit_card_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text('${card.bank} · •••• ${card.lastFour}'),
                  Text(
                    'Fechamento ${card.closingDay} · Vencimento ${card.dueDay}',
                  ),
                  Text(
                    'Validade ${card.expirationDate.toLocal().toString().substring(0, 10)}',
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatFinanceCurrency(card.limit),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreditCardFormDialog(
  BuildContext context, {
  CreditCard? card,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _CreditCardFormDialog(card: card),
  );
}

class _CreditCardFormDialog extends ConsumerStatefulWidget {
  const _CreditCardFormDialog({this.card});

  final CreditCard? card;

  @override
  ConsumerState<_CreditCardFormDialog> createState() =>
      _CreditCardFormDialogState();
}

class _CreditCardFormDialogState extends ConsumerState<_CreditCardFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _bankController;
  late final TextEditingController _limitController;
  late final TextEditingController _closingDayController;
  late final TextEditingController _dueDayController;
  late final TextEditingController _lastFourController;
  late final TextEditingController _expirationDateController;
  String? _error;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final card = widget.card;
    _nameController = TextEditingController(text: card?.name ?? '');
    _bankController = TextEditingController(text: card?.bank ?? '');
    _limitController = TextEditingController(text: card?.limit ?? '');
    _closingDayController = TextEditingController(
      text: card?.closingDay.toString() ?? '',
    );
    _dueDayController = TextEditingController(
      text: card?.dueDay.toString() ?? '',
    );
    _lastFourController = TextEditingController(text: card?.lastFour ?? '');
    _expirationDateController = TextEditingController(
      text: card == null
          ? ''
          : card.expirationDate.toLocal().toString().substring(0, 10),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bankController.dispose();
    _limitController.dispose();
    _closingDayController.dispose();
    _dueDayController.dispose();
    _lastFourController.dispose();
    _expirationDateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.card != null;
    return AlertDialog(
      title: Text(isEditing ? 'Editar cartão' : 'Novo cartão'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            // Evita cortar o label flutuante do primeiro campo.
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nome do cartão',
                  ),
                  validator: _requiredValidator('Informe o nome do cartão.'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _bankController,
                  decoration: const InputDecoration(labelText: 'Banco'),
                  validator: _requiredValidator('Informe o banco.'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _limitController,
                  decoration: const InputDecoration(labelText: 'Limite'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: validateFinanceAmount,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _closingDayController,
                  decoration: const InputDecoration(
                    labelText: 'Dia de fechamento (1–31)',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _validateDay,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _dueDayController,
                  decoration: const InputDecoration(
                    labelText: 'Dia de vencimento (1–31)',
                  ),
                  keyboardType: TextInputType.number,
                  validator: _validateDay,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _lastFourController,
                  decoration: const InputDecoration(
                    labelText: 'Últimos quatro dígitos',
                  ),
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  validator: (value) =>
                      value == null || !RegExp(r'^\d{4}$').hasMatch(value)
                      ? 'Informe exatamente quatro dígitos.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _expirationDateController,
                  decoration: const InputDecoration(
                    labelText: 'Validade (AAAA-MM-DD)',
                  ),
                  validator: (value) =>
                      value == null || DateTime.tryParse(value.trim()) == null
                      ? 'Informe uma data válida.'
                      : null,
                ),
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
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isEditing ? 'Salvar' : 'Cadastrar'),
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

    final repository = ref.read(financeRepositoryProvider);
    final name = _nameController.text.trim();
    final bank = _bankController.text.trim();
    final limit = normalizeFinanceAmount(_limitController.text);
    final closingDay = int.parse(_closingDayController.text.trim());
    final dueDay = int.parse(_dueDayController.text.trim());
    final lastFour = _lastFourController.text.trim();
    final expirationDate = DateTime.parse(
      _expirationDateController.text.trim(),
    );

    try {
      await financeRequest(() {
        if (widget.card == null) {
          return repository.createCreditCard(
            name: name,
            bank: bank,
            limit: limit,
            closingDay: closingDay,
            dueDay: dueDay,
            lastFour: lastFour,
            expirationDate: expirationDate,
          );
        }
        return repository.updateCreditCard(
          id: widget.card!.id,
          name: name,
          bank: bank,
          limit: limit,
          closingDay: closingDay,
          dueDay: dueDay,
          lastFour: lastFour,
          expirationDate: expirationDate,
        );
      });
      ref.invalidate(financeCreditCardsProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = financeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

FormFieldValidator<String> _requiredValidator(String message) {
  return (value) => value == null || value.trim().isEmpty ? message : null;
}

String? _validateDay(String? value) {
  final day = int.tryParse((value ?? '').trim());
  if (day == null || day < 1 || day > 31) {
    return 'Informe um dia entre 1 e 31.';
  }
  return null;
}

class _CreditCardsError extends StatelessWidget {
  const _CreditCardsError({required this.message, required this.onRetry});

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
