import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../providers/finance_providers.dart';
import '../utils/finance_presentation_helpers.dart';
import '../widgets/finance_transaction_list.dart';

class FinanceTransactionsScreen extends ConsumerWidget {
  const FinanceTransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref.watch(financeTransactionsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('MOVIMENTAÇÕES'),
        leading: IconButton(
          tooltip: 'Voltar ao resumo financeiro',
          onPressed: () => context.go('/finance'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: transactions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(financeErrorMessage(error)),
              TextButton(
                onPressed: () => ref.invalidate(financeTransactionsProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (items) => ListView(
          padding: const EdgeInsets.all(24),
          children: [FinanceTransactionList(transactions: items)],
        ),
      ),
    );
  }
}
