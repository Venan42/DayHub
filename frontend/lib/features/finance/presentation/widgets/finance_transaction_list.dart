import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../domain/entities/finance_transaction.dart';
import '../utils/finance_presentation_helpers.dart';

class FinanceTransactionList extends StatelessWidget {
  const FinanceTransactionList({
    required this.transactions,
    this.limit,
    super.key,
  });

  final List<FinanceTransaction> transactions;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final incomeTotal = sumFinanceCurrency(
      transactions
          .where((item) => item.type == FinanceTransactionType.income)
          .map((item) => item.amount),
    );
    final outcomeTotal = sumFinanceCurrency(
      transactions
          .where((item) => item.type == FinanceTransactionType.outcome)
          .map((item) => item.amount),
    );
    final displayedTransactions = limit == null
        ? transactions
        : transactions.take(limit!).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _TransactionTotal(
              label: 'ENTRADAS',
              amount: incomeTotal,
              icon: Icons.south_west,
            ),
            _TransactionTotal(
              label: 'SAÍDAS',
              amount: outcomeTotal,
              icon: Icons.north_east,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (transactions.isEmpty)
          const Text('Ainda não há movimentações registradas.')
        else ...[
          for (final transaction in displayedTransactions)
            _FinanceTransactionTile(transaction: transaction),
          if (limit != null && transactions.length > limit!)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.go('/finance/transactions'),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Ver todas as movimentações'),
              ),
            ),
        ],
      ],
    );
  }
}

class _TransactionTotal extends StatelessWidget {
  const _TransactionTotal({
    required this.label,
    required this.amount,
    required this.icon,
  });

  final String label;
  final String amount;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(label, style: Theme.of(context).textTheme.labelSmall),
        subtitle: Text(amount, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}

class _FinanceTransactionTile extends StatelessWidget {
  const _FinanceTransactionTile({required this.transaction});

  final FinanceTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == FinanceTransactionType.income;
    final title = transaction.description?.isNotEmpty == true
        ? transaction.description!
        : transaction.counterparty ?? (isIncome ? 'Entrada' : 'Saída');

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(isIncome ? Icons.south_west : Icons.north_east),
      title: Text(title),
      subtitle: Text(
        '${transaction.category ?? 'Sem categoria'} · '
        '${transaction.date.toLocal().toString().substring(0, 10)}',
      ),
      trailing: Text(
        '${isIncome ? '+' : '-'}${formatFinanceCurrency(transaction.amount)}',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }
}
