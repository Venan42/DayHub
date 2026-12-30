import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/finance_transaction.dart';
import '../providers/finance_providers.dart';
import '../widgets/finance_operation_dialogs.dart';

class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(financeSummaryProvider);
    final transactions = ref.watch(financeTransactionsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('FINANCEIRO')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  ref.refresh(financeSummaryProvider.future).then<void>((_) {}),
                  ref
                      .refresh(financeTransactionsProvider.future)
                      .then<void>((_) {}),
                ]);
              },
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Seu dinheiro, organizado.',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Acompanhe seu saldo e seus compromissos financeiros.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  summary.when(
                    loading: () => const SizedBox(
                      height: 220,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, _) => _SummaryError(
                      message: _errorMessage(error),
                      onRetry: () => ref.invalidate(financeSummaryProvider),
                    ),
                    data: (data) => _SummaryContent(
                      totalBalance: data.totalBalance,
                      monthlySubscriptions: data.monthlySubscriptionCost,
                      yearlySubscriptions: data.yearlySubscriptionCost,
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton.icon(
                        onPressed: () =>
                            showFinanceMoneyDialog(context, isIncome: true),
                        icon: const Icon(Icons.add),
                        label: const Text('Entrada'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            showFinanceMoneyDialog(context, isIncome: false),
                        icon: const Icon(Icons.remove),
                        label: const Text('Saída'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => showIncomeSeparationDialog(context),
                        icon: const Icon(Icons.pie_chart_outline),
                        label: const Text('Separar renda'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'MOVIMENTAÇÕES',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 12),
                  transactions.when(
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (error, _) => _SummaryError(
                      message: _errorMessage(error),
                      onRetry: () =>
                          ref.invalidate(financeTransactionsProvider),
                    ),
                    data: _buildTransactions,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'ACESSO RÁPIDO',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 650 ? 3 : 1;
                      return GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: columns == 1 ? 4.2 : 1.8,
                        children: const [
                          _FinanceShortcut(
                            title: 'Carteiras',
                            subtitle: 'Contas e dinheiro disponível',
                            icon: Icons.account_balance_wallet_outlined,
                            path: '/finance/wallets',
                          ),
                          _FinanceShortcut(
                            title: 'Cofrinhos',
                            subtitle: 'Metas e valores guardados',
                            icon: Icons.savings_outlined,
                            path: '/finance/piggy-banks',
                          ),
                          _FinanceShortcut(
                            title: 'Cartões',
                            subtitle: 'Cartões e faturas',
                            icon: Icons.credit_card_outlined,
                            path: '/finance/credit-cards',
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTransactions(List<FinanceTransaction> transactions) {
    final incomeTotal = transactions
        .where((item) => item.type == FinanceTransactionType.income)
        .fold<double>(
          0,
          (total, item) => total + (double.tryParse(item.amount) ?? 0),
        );
    final outcomeTotal = transactions
        .where((item) => item.type == FinanceTransactionType.outcome)
        .fold<double>(
          0,
          (total, item) => total + (double.tryParse(item.amount) ?? 0),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _TransactionTotal(
              label: 'ENTRADAS',
              amount: _formatCurrency(incomeTotal.toStringAsFixed(2)),
              icon: Icons.south_west,
            ),
            _TransactionTotal(
              label: 'SAÍDAS',
              amount: _formatCurrency(outcomeTotal.toStringAsFixed(2)),
              icon: Icons.north_east,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (transactions.isEmpty)
          const Text('Ainda não há movimentações registradas.')
        else
          for (final transaction in transactions.take(10))
            _TransactionTile(transaction: transaction),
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

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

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
        '${isIncome ? '+' : '-'}${_formatCurrency(transaction.amount)}',
        style: Theme.of(context).textTheme.titleSmall,
      ),
    );
  }
}

class _FinanceShortcut extends StatelessWidget {
  const _FinanceShortcut({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.path,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String path;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: isDark ? AppColors.yellowMuted : Colors.grey.shade300,
        ),
      ),
      child: InkWell(
        onTap: () => context.go(path),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryContent extends StatelessWidget {
  const _SummaryContent({
    required this.totalBalance,
    required this.monthlySubscriptions,
    required this.yearlySubscriptions,
    required this.isDark,
  });

  final String totalBalance;
  final String monthlySubscriptions;
  final String yearlySubscriptions;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SummaryCard(
          label: 'SALDO TOTAL',
          amount: _formatCurrency(totalBalance),
          icon: Icons.account_balance_outlined,
          isDark: isDark,
          highlighted: true,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 600 ? 2 : 1;
            final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: width,
                  child: _SummaryCard(
                    label: 'ASSINATURAS / MÊS',
                    amount: _formatCurrency(monthlySubscriptions),
                    icon: Icons.autorenew,
                    isDark: isDark,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _SummaryCard(
                    label: 'ASSINATURAS / ANO',
                    amount: _formatCurrency(yearlySubscriptions),
                    icon: Icons.calendar_month_outlined,
                    isDark: isDark,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.amount,
    required this.icon,
    required this.isDark,
    this.highlighted = false,
  });

  final String label;
  final String amount;
  final IconData icon;
  final bool isDark;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final borderColor = highlighted
        ? AppColors.yellow
        : isDark
        ? AppColors.yellowMuted
        : Colors.grey.shade300;

    return Container(
      constraints: const BoxConstraints(minHeight: 116),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: borderColor, width: highlighted ? 1.5 : 1),
      ),
      child: Row(
        children: [
          Icon(icon, size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(height: 8),
                Text(
                  amount,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: highlighted ? 24 : 20,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryError extends StatelessWidget {
  const _SummaryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 180),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.errorRed),
        color: Theme.of(context).colorScheme.surface,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }
}

String _formatCurrency(String amount) {
  final value = double.tryParse(amount);
  if (value == null) return 'R\$ $amount';
  final formatted = value.toStringAsFixed(2).split('.');
  final groupedInteger = formatted[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'R\$ $groupedInteger,${formatted[1]}';
}

String _errorMessage(Object error) {
  if (error is Failure) return error.message;
  if (error is FormatException) {
    return 'O servidor retornou dados financeiros inválidos.';
  }
  return 'Não foi possível carregar o resumo financeiro.';
}
