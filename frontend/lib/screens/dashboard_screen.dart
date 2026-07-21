import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_api.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/metric_card.dart';
import '../widgets/pending_emis_sheet.dart';

class DashboardScreen extends StatefulWidget {
  final FinanceApi api;
  final VoidCallback onViewAllLoans;

  const DashboardScreen({super.key, required this.api, required this.onViewAllLoans});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<_DashboardData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DashboardData> _load() async {
    final results = await Future.wait([
      widget.api.fetchDashboardSummary(),
      widget.api.fetchLoans(),
    ]);
    return _DashboardData(
      summary: results[0] as DashboardSummary,
      loans: results[1] as List<Loan>,
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not mark as paid: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: FutureBuilder<_DashboardData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(message: '${snapshot.error}', onRetry: _refresh);
          }
          final data = snapshot.data!;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: _DashboardContent(
              summary: data.summary,
              loans: data.loans,
              onViewAllLoans: widget.onViewAllLoans,
              onTapPendingRing: () => showPendingEmisSheet(
                context,
                pendingLoans: data.loans.where((l) => l.status != LoanStatus.cleared).toList(),
                totalEmisThisMonth: data.summary.emisTotalCount,
                onMarkPaid: _markPaid,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DashboardData {
  final DashboardSummary summary;
  final List<Loan> loans;
  _DashboardData({required this.summary, required this.loans});
}

class _ErrorState extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 40, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('Could not reach the server', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  final DashboardSummary summary;
  final List<Loan> loans;
  final VoidCallback onViewAllLoans;
  final VoidCallback onTapPendingRing;

  const _DashboardContent({
    required this.summary,
    required this.loans,
    required this.onViewAllLoans,
    required this.onTapPendingRing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Overview',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Good evening',
                        style: theme.textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w600, fontSize: 21),
                      ),
                    ],
                  ),
                  const CircleAvatar(
                    radius: 20,
                    backgroundColor: Color(0xFFF1EFE8),
                    child: Icon(Icons.person_outline_rounded, color: Color(0xFF6B6A64)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.9,
                children: [
                  MetricCard(label: 'Total income', value: formatInr(summary.totalIncome)),
                  MetricCard(label: 'Total expenses', value: formatInr(summary.totalExpenses)),
                  MetricCard(label: 'EMIs this month', value: formatInr(summary.totalEmiDue)),
                  MetricCard(
                    label: 'Net savings',
                    value: formatInr(summary.netSavings),
                    valueColor: theme.financeColors.success,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 13,
                      child: _LoansOverviewCard(loans: loans, onViewAll: onViewAllLoans),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 10,
                      child: _EmiRingCard(summary: summary, onTapPending: onTapPendingRing),
                    ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _LoansOverviewCard extends StatelessWidget {
  final List<Loan> loans;
  final VoidCallback onViewAll;
  const _LoansOverviewCard({required this.loans, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topLoans = loans.take(3).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Loans overview',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            if (topLoans.isEmpty)
              Text('No loans yet',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant))
            else
              for (final loan in topLoans) ...[
                _MiniLoanBar(loan: loan),
                if (loan != topLoans.last) const SizedBox(height: 10),
              ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(onPressed: onViewAll, child: const Text('View all loans')),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniLoanBar extends StatelessWidget {
  final Loan loan;
  const _MiniLoanBar({required this.loan});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = loan.progress < 0.4
        ? theme.colorScheme.error
        : loan.progress < 0.85
            ? const Color(0xFFEF9F27)
            : theme.financeColors.success;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(loan.lender, style: theme.textTheme.bodySmall),
            Text(
              '${formatInr(loan.paidAmount)} / ${formatInr(loan.principal)}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: loan.progress,
            minHeight: 6,
            backgroundColor: const Color(0xFFF1EFE8),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _EmiRingCard extends StatelessWidget {
  final DashboardSummary summary;
  final VoidCallback onTapPending;
  const _EmiRingCard({required this.summary, required this.onTapPending});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paid = summary.emisPaidCount;
    final total = summary.emisTotalCount == 0 ? 1 : summary.emisTotalCount;
    final pending = summary.emisTotalCount - summary.emisPaidCount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('EMI status',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Center(
              child: Semantics(
                button: true,
                label: '$pending EMIs pending this month. Double tap to view.',
                child: InkWell(
                  onTap: onTapPending,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 100,
                    height: 100,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 100,
                          height: 100,
                          child: CircularProgressIndicator(
                            value: paid / total,
                            strokeWidth: 8,
                            strokeCap: StrokeCap.round,
                            backgroundColor: const Color(0xFFF1EFE8),
                            valueColor: AlwaysStoppedAnimation(theme.financeColors.success),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('$paid/$total',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600)),
                            Text('paid',
                                style: theme.textTheme.labelSmall
                                    ?.copyWith(color: theme.colorScheme.outline)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '$pending EMIs pending — tap ring to view',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}
