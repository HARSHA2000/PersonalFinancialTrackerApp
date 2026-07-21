import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_api.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/loan_card.dart';

class LoansScreen extends StatefulWidget {
  final FinanceApi api;
  const LoansScreen({super.key, required this.api});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> {
  late Future<List<Loan>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.fetchLoans();
  }

  Future<void> _refresh() async {
    setState(() => _future = widget.api.fetchLoans());
    await _future;
  }

  Future<void> _markPaid(Loan loan) async {
    try {
      await widget.api.markEmiPaid(loan.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${loan.lender} marked as paid')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  void _viewDetails(Loan loan) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LoanDetailScreen(api: widget.api, loan: loan)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Loans'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add loan',
            onPressed: () {
              // A dedicated "add loan" form mirrors add_entry_screen's pattern —
              // left as a follow-up since the request focused on tracking, not entry.
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Add loan form goes here')));
            },
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<Loan>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Could not load loans: ${snapshot.error}'));
            }
            final loans = snapshot.data ?? [];
            final totalOutstanding = loans.fold<double>(0, (s, l) => s + l.outstanding);
            final totalPaid = loans.fold<double>(0, (s, l) => s + l.paidAmount);

            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(label: 'Total outstanding', value: formatInr(totalOutstanding)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatTile(
                          label: 'Paid off so far',
                          value: formatInr(totalPaid),
                          valueColor: Theme.of(context).financeColors.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: _StatTile(label: 'Active loans', value: '${loans.length}')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (loans.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Center(child: Text('No loans added yet')),
                    )
                  else
                    for (final loan in loans)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LoanCard(
                          loan: loan,
                          onViewDetails: () => _viewDetails(loan),
                          onMarkPaid: () => _markPaid(loan),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  const _StatTile({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF1EFE8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600, color: valueColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Loan detail screen — full payment history plus a foreclose action, per
/// the original spec: EMIs pending, monthly EMI, foreclose amount if known.
class LoanDetailScreen extends StatefulWidget {
  final FinanceApi api;
  final Loan loan;
  const LoanDetailScreen({super.key, required this.api, required this.loan});

  @override
  State<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends State<LoanDetailScreen> {
  late Future<List<LoanPayment>> _paymentsFuture;

  @override
  void initState() {
    super.initState();
    _paymentsFuture = widget.api.fetchLoanPayments(widget.loan.id);
  }

  Future<void> _confirmForeclose() async {
    final controller = TextEditingController(
      text: widget.loan.forecloseAmount?.toStringAsFixed(0) ?? '',
    );
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Foreclose loan'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: false),
          decoration: const InputDecoration(labelText: 'Amount actually paid'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (amount == null || amount <= 0) return;

    try {
      await widget.api.forecloseLoan(widget.loan.id, amountPaid: amount);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Loan foreclosed')));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final loan = widget.loan;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(loan.lender)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _detailRow(theme, 'EMI amount', formatInr(loan.emiAmount)),
                    _detailRow(theme, 'EMIs remaining', '${loan.emisRemaining}'),
                    _detailRow(theme, 'Outstanding', formatInr(loan.outstanding)),
                    _detailRow(theme, 'Principal', formatInr(loan.principal)),
                    if (loan.interestRate != null)
                      _detailRow(theme, 'Interest rate', '${loan.interestRate}% p.a.'),
                    if (loan.forecloseAmount != null)
                      _detailRow(theme, 'Foreclose amount', formatInr(loan.forecloseAmount!)),
                    if (loan.nextDueDate != null)
                      _detailRow(theme, 'Next due', formatFullDate(loan.nextDueDate!)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (loan.status != LoanStatus.cleared)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _confirmForeclose,
                  child: const Text('Foreclose this loan'),
                ),
              ),
            const SizedBox(height: 20),
            Text('Payment history', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            FutureBuilder<List<LoanPayment>>(
              future: _paymentsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final payments = snapshot.data ?? [];
                if (payments.isEmpty) {
                  return Text('No payments recorded yet',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant));
                }
                return Column(
                  children: [
                    for (final p in payments)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          p.type == 'foreclose' ? Icons.flag_rounded : Icons.check_circle_outline,
                          color: theme.financeColors.success,
                        ),
                        title: Text(formatInr(p.amount)),
                        subtitle: Text(formatFullDate(p.paymentDate)),
                        trailing: Text(p.type),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          Text(value, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
