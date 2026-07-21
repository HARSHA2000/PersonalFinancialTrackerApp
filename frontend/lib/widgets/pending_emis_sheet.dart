import 'package:flutter/material.dart';
import '../models/models.dart';
import '../utils/formatters.dart';

/// Opens the pending-EMIs bottom sheet. Call this from the dashboard when
/// the pending slice of the EMI ring is tapped.
Future<void> showPendingEmisSheet(
  BuildContext context, {
  required List<Loan> pendingLoans,
  required int totalEmisThisMonth,
  required void Function(Loan loan) onMarkPaid,
}) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFFF1EFE8),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDAD8CF),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pending EMIs — this month',
                      style: Theme.of(sheetContext)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${pendingLoans.length} of $totalEmisThisMonth',
                      style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(
                            color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (pendingLoans.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Nothing pending — all EMIs are paid for this month.',
                    style: Theme.of(sheetContext)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: Theme.of(sheetContext).colorScheme.onSurfaceVariant),
                  ),
                )
              else
                SizedBox(
                  height: 168,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: pendingLoans.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final loan = pendingLoans[index];
                      return _PendingEmiCard(
                        loan: loan,
                        onMarkPaid: () {
                          onMarkPaid(loan);
                          Navigator.of(sheetContext).pop();
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _PendingEmiCard extends StatelessWidget {
  final Loan loan;
  final VoidCallback onMarkPaid;

  const _PendingEmiCard({required this.loan, required this.onMarkPaid});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 190,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: theme.colorScheme.errorContainer,
                child: Icon(loan.icon, size: 16, color: theme.colorScheme.error),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loan.lender,
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            formatInr(loan.emiAmount),
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 20),
          ),
          Text(
            loan.nextDueDate != null ? 'Due ${formatDayMonth(loan.nextDueDate!)}' : 'Due date not set',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onMarkPaid,
              icon: const Icon(Icons.check_rounded, size: 16),
              label: const Text('Mark as paid'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
