import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_api.dart';
import '../utils/formatters.dart';
import '../widgets/investment_card.dart';

class InvestmentsScreen extends StatefulWidget {
  final FinanceApi api;
  const InvestmentsScreen({super.key, required this.api});

  @override
  State<InvestmentsScreen> createState() => _InvestmentsScreenState();
}

class _InvestmentsScreenState extends State<InvestmentsScreen> {
  late Future<List<Investment>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.fetchInvestments();
  }

  Future<void> _refresh() async {
    setState(() => _future = widget.api.fetchInvestments());
    await _future;
  }

  Future<void> _markPaid(Investment inv) async {
    try {
      await widget.api.markInvestmentPaid(inv.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${inv.name} contribution logged')));
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  void _viewContributions(Investment inv) async {
    final payments = await widget.api.fetchInvestmentPayments(inv.id);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(inv.name, style: Theme.of(sheetContext).textTheme.titleMedium),
              const SizedBox(height: 12),
              if (payments.isEmpty)
                const Text('No contributions logged yet')
              else
                for (final p in payments)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.trending_up_rounded),
                    title: Text(formatInr(p.amount)),
                    subtitle: Text(formatFullDate(p.paymentDate)),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Savings and investments'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Add investment',
            onPressed: () {
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('Add investment form goes here')));
            },
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<Investment>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Could not load investments: ${snapshot.error}'));
            }
            final investments = snapshot.data ?? [];
            final totalInvested = investments.fold<double>(0, (s, i) => s + i.totalInvested);
            final monthlyCommitment = investments.fold<double>(0, (s, i) => s + i.monthlyAmount);

            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(child: _StatTile(label: 'Total invested', value: formatInr(totalInvested))),
                      const SizedBox(width: 8),
                      Expanded(
                          child:
                              _StatTile(label: 'Monthly commitment', value: formatInr(monthlyCommitment))),
                      const SizedBox(width: 8),
                      Expanded(child: _StatTile(label: 'Active plans', value: '${investments.length}')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (investments.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Center(child: Text('No investments added yet')),
                    )
                  else
                    for (final inv in investments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InvestmentCard(
                          investment: inv,
                          onViewContributions: () => _viewContributions(inv),
                          onMarkPaid: () => _markPaid(inv),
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
  const _StatTile({required this.label, required this.value});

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
          Text(value,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
