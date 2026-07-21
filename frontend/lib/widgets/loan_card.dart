import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class LoanCard extends StatelessWidget {
  final Loan loan;
  final VoidCallback onViewDetails;
  final VoidCallback onMarkPaid;

  const LoanCard({
    super.key,
    required this.loan,
    required this.onViewDetails,
    required this.onMarkPaid,
  });

  /// Progress-based color: low payoff reads urgent (red), mid-way reads
  /// amber, nearly cleared reads green — independent of the raw status enum,
  /// since "active" alone doesn't tell you how close you are to done.
  Color _barColor(BuildContext context) {
    final finance = Theme.of(context).financeColors;
    final scheme = Theme.of(context).colorScheme;
    if (loan.status == LoanStatus.cleared) return finance.success;
    if (loan.progress < 0.4) return scheme.error;
    if (loan.progress < 0.85) return const Color(0xFFEF9F27);
    return finance.success;
  }

  ({Color fg, Color bg, String label}) _statusBadge(BuildContext context) {
    final finance = Theme.of(context).financeColors;
    final scheme = Theme.of(context).colorScheme;
    switch (loan.status) {
      case LoanStatus.cleared:
        return (fg: finance.success, bg: finance.successContainer, label: 'cleared');
      case LoanStatus.forecloseImminent:
        return (fg: finance.warning, bg: finance.warningContainer, label: 'foreclose soon');
      case LoanStatus.active:
        return loan.progress >= 0.6
            ? (fg: finance.warning, bg: finance.warningContainer, label: 'active')
            : (fg: scheme.error, bg: scheme.errorContainer, label: 'active');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badge = _statusBadge(context);
    final barColor = _barColor(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loan.lender,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'EMI ${formatInr(loan.emiAmount)} · ${loan.emisRemaining} remaining',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration:
                      BoxDecoration(color: badge.bg, borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    badge.label,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: badge.fg, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: loan.progress,
                minHeight: 6,
                backgroundColor: const Color(0xFFF1EFE8),
                valueColor: AlwaysStoppedAnimation(barColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${formatInr(loan.paidAmount)} paid',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                Text(
                  '${formatInr(loan.principal)} total',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onViewDetails,
                    child: const Text('View details'),
                  ),
                ),
                if (loan.status != LoanStatus.cleared) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                      onPressed: onMarkPaid,
                      child: const Text('Mark EMI paid'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
