import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/errors/failure.dart';
import '../../domain/entities/wallet.dart';
import '../providers/finance_providers.dart';

Future<void> showFinanceMoneyDialog(
  BuildContext context,
  {required bool isIncome}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _MoneyOperationDialog(isIncome: isIncome),
  );
}

Future<void> showIncomeSeparationDialog(
  BuildContext context,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _IncomeSeparationDialog(),
  );
}

class _MoneyOperationDialog extends ConsumerStatefulWidget {
  const _MoneyOperationDialog({required this.isIncome});

  final bool isIncome;

  @override
  ConsumerState<_MoneyOperationDialog> createState() =>
      _MoneyOperationDialogState();
}

class _MoneyOperationDialogState extends ConsumerState<_MoneyOperationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _counterpartyController = TextEditingController();
  final _categoryController = TextEditingController();
  final _descriptionController = TextEditingController();
  String? _walletId;
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _counterpartyController.dispose();
    _categoryController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isIncome ? 'Registrar entrada' : 'Registrar saída';
    final walletsState = ref.watch(financeWalletsProvider);
    final canChooseWallet = walletsState.asData?.value.any(
          (wallet) => double.tryParse(wallet.balance) != null,
        ) ??
        false;
    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 440,
        child: walletsState.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (error, _) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_errorMessage(error)),
                  TextButton(
                    onPressed: () => ref.invalidate(financeWalletsProvider),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
              data: _buildForm,
            ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed:
              _isSaving || !canChooseWallet ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvar'),
        ),
      ],
    );
  }

  Widget _buildForm(List<Wallet> wallets) {
    final eligibleWallets = wallets
        .where((wallet) => double.tryParse(wallet.balance) != null)
        .toList();
    if (eligibleWallets.isEmpty) {
      return const Text('Cadastre uma carteira antes de registrar movimentações.');
    }

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            DropdownButtonFormField<String>(
              initialValue: _walletId ?? eligibleWallets.first.id,
              decoration: const InputDecoration(labelText: 'Carteira'),
              items: eligibleWallets
                  .map(
                    (wallet) => DropdownMenuItem(
                      value: wallet.id,
                      child: Text('${wallet.name} · R\$ ${wallet.balance}'),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _walletId = value),
            ),
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(labelText: 'Valor'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: _validateAmount,
            ),
            TextFormField(
              controller: _counterpartyController,
              decoration: InputDecoration(
                labelText: widget.isIncome ? 'Origem' : 'Destino',
              ),
              validator: widget.isIncome
                  ? (value) => value == null || value.trim().isEmpty
                        ? 'Informe a origem da entrada.'
                        : null
                  : (value) => value == null || value.trim().isEmpty
                        ? 'Informe o destino da saída.'
                        : null,
            ),
            TextFormField(
              controller: _categoryController,
              decoration: const InputDecoration(labelText: 'Categoria'),
            ),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(labelText: 'Descrição'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final wallets = ref
        .read(financeWalletsProvider)
        .asData
        ?.value
        .where((wallet) => double.tryParse(wallet.balance) != null)
        .toList();
    final walletId = _walletId ??
        (wallets == null || wallets.isEmpty ? null : wallets.first.id);
    if (!_formKey.currentState!.validate() || walletId == null) return;
    setState(() {
      _error = null;
      _isSaving = true;
    });

    final repository = ref.read(financeRepositoryProvider);
    final amount = _amountController.text.trim().replaceAll(',', '.');
    final category = _categoryController.text.trim();
    final description = _descriptionController.text.trim();
    final counterparty = _counterpartyController.text.trim();

    try {
      await financeRequest(() {
        if (widget.isIncome) {
          return repository.addMoney(
            walletId: walletId,
            amount: amount,
            moneyFrom: counterparty,
            category: category,
            description: description,
          );
        }
        return repository.subtractMoney(
          walletId: walletId,
          amount: amount,
          moneyTo: counterparty,
          category: category,
          description: description,
        );
      });
      ref
        ..invalidate(financeSummaryProvider)
        ..invalidate(financeTransactionsProvider)
        ..invalidate(financeWalletsProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _IncomeSeparationDialog extends ConsumerStatefulWidget {
  const _IncomeSeparationDialog();

  @override
  ConsumerState<_IncomeSeparationDialog> createState() =>
      _IncomeSeparationDialogState();
}

class _IncomeSeparationDialogState
    extends ConsumerState<_IncomeSeparationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _sourceController = TextEditingController();
  final _bankController = TextEditingController();
  String _category = 'cash';
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _sourceController.dispose();
    _bankController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Separar renda'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                TextFormField(
                  controller: _amountController,
                  decoration: const InputDecoration(labelText: 'Valor'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _validateAmount,
                ),
                TextFormField(
                  controller: _sourceController,
                  decoration: const InputDecoration(labelText: 'Origem'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Informe a origem da renda.'
                      : null,
                ),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Tipo de carteira'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Dinheiro')),
                    DropdownMenuItem(value: 'bank', child: Text('Banco')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
                if (_category == 'bank')
                  TextFormField(
                    controller: _bankController,
                    decoration: const InputDecoration(labelText: 'Banco'),
                    validator: (value) =>
                        _category == 'bank' &&
                            (value == null || value.trim().isEmpty)
                        ? 'Informe o banco.'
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
              : const Text('Separar'),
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
        () => ref.read(financeRepositoryProvider).separateIncome(
          amount: _amountController.text.trim().replaceAll(',', '.'),
          moneyFrom: _sourceController.text.trim(),
          category: _category,
          bank: _category == 'bank' ? _bankController.text.trim() : null,
        ),
      );
      ref
        ..invalidate(financeSummaryProvider)
        ..invalidate(financeTransactionsProvider)
        ..invalidate(financeWalletsProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

String? _validateAmount(String? value) {
  final amount = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  if (amount == null || amount <= 0) return 'Informe um valor maior que zero.';
  return null;
}

String _errorMessage(Object error) {
  if (error is Failure) return error.message;
  if (error is FormatException) return error.message;
  return 'Não foi possível concluir a operação.';
}
