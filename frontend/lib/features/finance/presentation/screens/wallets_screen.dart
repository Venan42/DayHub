import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/wallet.dart';
import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';
import '../widgets/finance_operation_dialogs.dart';

class WalletsScreen extends ConsumerWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallets = ref.watch(financeWalletsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('CARTEIRAS'),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: wallets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _WalletsError(
          message: financeErrorMessage(error),
          onRetry: () => ref.invalidate(financeWalletsProvider),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text('Cadastre sua primeira carteira para começar.'),
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  for (final wallet in items) _WalletCard(wallet: wallet),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCreateWalletDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Nova carteira'),
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.wallet});

  final Wallet wallet;

  @override
  Widget build(BuildContext context) {
    final category = wallet.category == 'bank'
        ? wallet.bank ?? 'Banco'
        : 'Dinheiro';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.account_balance_wallet_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    wallet.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(category),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatFinanceCurrency(wallet.balance),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () => showFinanceMoneyDialog(
                    context,
                    isIncome: true,
                    initialWalletId: wallet.id,
                  ),
                  child: const Text('Aportar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreateWalletDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _CreateWalletDialog(),
  );
}

class _CreateWalletDialog extends ConsumerStatefulWidget {
  const _CreateWalletDialog();

  @override
  ConsumerState<_CreateWalletDialog> createState() =>
      _CreateWalletDialogState();
}

class _CreateWalletDialogState extends ConsumerState<_CreateWalletDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController(text: '0.00');
  final _bankController = TextEditingController();
  String _category = 'cash';
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    _bankController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nova carteira'),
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
                      ? 'Informe o nome da carteira.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _balanceController,
                  decoration: const InputDecoration(labelText: 'Saldo inicial'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: validateNonnegativeFinanceAmount,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Dinheiro')),
                    DropdownMenuItem(value: 'bank', child: Text('Banco')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
                if (_category == 'bank') ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bankController,
                    decoration: const InputDecoration(labelText: 'Banco'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Informe o banco.'
                        : null,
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

    try {
      await financeRequest(
        () => ref
            .read(financeRepositoryProvider)
            .createWallet(
              name: _nameController.text.trim(),
              balance: normalizeFinanceAmount(_balanceController.text),
              category: _category,
              bank: _category == 'bank' ? _bankController.text.trim() : null,
            ),
      );
      ref
        ..invalidate(financeWalletsProvider)
        ..invalidate(financeSummaryProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) setState(() => _error = financeErrorMessage(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _WalletsError extends StatelessWidget {
  const _WalletsError({required this.message, required this.onRetry});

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
