import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/piggy_bank.dart';
import '../../domain/entities/wallet.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';

class PiggyBanksScreen extends ConsumerWidget {
  const PiggyBanksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final piggyBanks = ref.watch(financePiggyBanksProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('COFRINHOS'),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: piggyBanks.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _PiggyBanksError(
          message: financeErrorMessage(error),
          onRetry: () => ref.invalidate(financePiggyBanksProvider),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text('Cadastre seu primeiro cofrinho para começar.'),
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  for (final piggyBank in items)
                    _PiggyBankCard(piggyBank: piggyBank),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCreatePiggyBankDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Novo cofrinho'),
      ),
    );
  }
}

class _PiggyBankCard extends StatelessWidget {
  const _PiggyBankCard({required this.piggyBank});

  final PiggyBank piggyBank;

  @override
  Widget build(BuildContext context) {
    final objective = double.tryParse(piggyBank.objective ?? '');
    final stored = double.tryParse(piggyBank.stored);
    final progress = objective == null || stored == null || objective <= 0
        ? null
        : (stored / objective).clamp(0.0, 1.0).toDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.savings_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    piggyBank.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  formatFinanceCurrency(piggyBank.stored),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            if (piggyBank.objective != null) ...[
              const SizedBox(height: 8),
              Text(
                'Meta: ${formatFinanceCurrency(piggyBank.objective!)}'
                '${piggyBank.getUntil == null ? '' : ' · Até ${piggyBank.getUntil!.toLocal().toString().substring(0, 10)}'}',
              ),
              if (progress != null) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(value: progress),
              ],
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showPiggyBankContributionDialog(
                  context,
                  piggyBankId: piggyBank.id,
                ),
                icon: const Icon(Icons.add),
                label: const Text('Fazer aporte'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreatePiggyBankDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _CreatePiggyBankDialog(),
  );
}

class _CreatePiggyBankDialog extends ConsumerStatefulWidget {
  const _CreatePiggyBankDialog();

  @override
  ConsumerState<_CreatePiggyBankDialog> createState() =>
      _CreatePiggyBankDialogState();
}

class _CreatePiggyBankDialogState
    extends ConsumerState<_CreatePiggyBankDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _objectiveController = TextEditingController();
  final _getUntilController = TextEditingController();
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _objectiveController.dispose();
    _getUntilController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Novo cofrinho'),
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
                  decoration: const InputDecoration(labelText: 'Nome'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Informe o nome do cofrinho.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _objectiveController,
                  decoration: const InputDecoration(
                    labelText: 'Valor da meta (opcional)',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    return validateFinanceAmount(value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _getUntilController,
                  decoration: const InputDecoration(
                    labelText: 'Data da meta (AAAA-MM-DD, opcional)',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) return null;
                    return DateTime.tryParse(value.trim()) == null
                        ? 'Informe uma data válida.'
                        : null;
                  },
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
              : const Text('Criar'),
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

    final objective = _objectiveController.text.trim();
    final getUntil = _getUntilController.text.trim();
    try {
      await financeRequest(
        () => ref
            .read(financeRepositoryProvider)
            .createPiggyBank(
              name: _nameController.text.trim(),
              stored: '0',
              objective: objective.isEmpty
                  ? null
                  : normalizeFinanceAmount(objective),
              getUntil: getUntil.isEmpty ? null : DateTime.parse(getUntil),
            ),
      );
      ref.invalidate(financePiggyBanksProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = financeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

Future<void> showPiggyBankContributionDialog(
  BuildContext context, {
  required String piggyBankId,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) =>
        _PiggyBankContributionDialog(piggyBankId: piggyBankId),
  );
}

class _PiggyBankContributionDialog extends ConsumerStatefulWidget {
  const _PiggyBankContributionDialog({required this.piggyBankId});

  final String piggyBankId;

  @override
  ConsumerState<_PiggyBankContributionDialog> createState() =>
      _PiggyBankContributionDialogState();
}

class _PiggyBankContributionDialogState
    extends ConsumerState<_PiggyBankContributionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  String? _walletId;
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final walletsState = ref.watch(financeWalletsProvider);
    final wallets = walletsState.asData?.value ?? const <Wallet>[];
    return AlertDialog(
      title: const Text('Aporte ao cofrinho'),
      content: SizedBox(
        width: 440,
        child: walletsState.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(financeErrorMessage(error)),
              TextButton(
                onPressed: () => ref.invalidate(financeWalletsProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
          data: (items) => items.isEmpty
              ? const Text('Cadastre uma carteira antes de fazer um aporte.')
              : Form(
                  key: _formKey,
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
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue:
                            items.any((wallet) => wallet.id == _walletId)
                            ? _walletId
                            : items.first.id,
                        decoration: const InputDecoration(
                          labelText: 'Carteira de origem',
                        ),
                        items: items
                            .map(
                              (wallet) => DropdownMenuItem(
                                value: wallet.id,
                                child: Text(
                                  '${wallet.name} · '
                                  '${formatFinanceCurrency(wallet.balance)}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => _walletId = value),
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
          onPressed: _isSaving || wallets.isEmpty ? null : _submit,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Aportar'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final walletId =
        _walletId ??
        ref.read(financeWalletsProvider).asData?.value.firstOrNull?.id;
    if (!_formKey.currentState!.validate() || walletId == null) return;
    setState(() {
      _error = null;
      _isSaving = true;
    });

    try {
      await financeRequest(
        () => ref
            .read(financeRepositoryProvider)
            .addMoneyToPiggyBank(
              piggyBankId: widget.piggyBankId,
              walletId: walletId,
              amount: normalizeFinanceAmount(_amountController.text),
            ),
      );
      ref
        ..invalidate(financePiggyBanksProvider)
        ..invalidate(financeWalletsProvider)
        ..invalidate(financeSummaryProvider)
        ..invalidate(financeTransactionsProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = financeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _PiggyBanksError extends StatelessWidget {
  const _PiggyBanksError({required this.message, required this.onRetry});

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
