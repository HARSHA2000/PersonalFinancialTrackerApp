package repository

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/harsha/finance-tracker-backend/internal/models"
)

type SummaryRepository struct {
	pool *pgxpool.Pool
}

func NewSummaryRepository(pool *pgxpool.Pool) *SummaryRepository {
	return &SummaryRepository{pool: pool}
}

// GetDashboardSummary computes the current month's numbers live by
// aggregating the source tables. This is simple and always correct;
// if it ever becomes a bottleneck, swap the aggregation queries below
// for reads from the precomputed `monthly_summary` table (refreshed by
// RefreshMonthlySummary) instead of rewriting the handler.
func (r *SummaryRepository) GetDashboardSummary(ctx context.Context) (*models.DashboardSummary, error) {
	now := time.Now()
	monthStart := time.Date(now.Year(), now.Month(), 1, 0, 0, 0, 0, now.Location())
	monthEnd := monthStart.AddDate(0, 1, -1)

	summary := &models.DashboardSummary{Month: monthStart.Format("2006-01-02")}

	// Income received this month
	if err := r.pool.QueryRow(ctx, `
		SELECT COALESCE(SUM(amount), 0) FROM income_entries
		WHERE status = 'received' AND entry_date BETWEEN $1 AND $2
	`, monthStart, monthEnd).Scan(&summary.TotalIncome); err != nil {
		return nil, fmt.Errorf("summing income: %w", err)
	}

	// Expenses this month
	if err := r.pool.QueryRow(ctx, `
		SELECT COALESCE(SUM(amount), 0) FROM expenses
		WHERE expense_date BETWEEN $1 AND $2
	`, monthStart, monthEnd).Scan(&summary.TotalExpenses); err != nil {
		return nil, fmt.Errorf("summing expenses: %w", err)
	}

	// EMI payments made this month
	if err := r.pool.QueryRow(ctx, `
		SELECT COALESCE(SUM(amount), 0) FROM loan_payments
		WHERE type = 'emi' AND payment_date BETWEEN $1 AND $2
	`, monthStart, monthEnd).Scan(&summary.TotalEMIPaid); err != nil {
		return nil, fmt.Errorf("summing emi payments: %w", err)
	}

	// EMI amount still due this month = sum of emi_amount for active loans
	// minus what's already been paid this month (a rough but useful figure —
	// exact due tracking would need a per-loan "paid this cycle" flag).
	if err := r.pool.QueryRow(ctx, `
		SELECT COALESCE(SUM(emi_amount), 0) FROM loans WHERE status = 'active'
	`).Scan(&summary.TotalEMIDue); err != nil {
		return nil, fmt.Errorf("summing emi due: %w", err)
	}

	// Investment contributions this month
	if err := r.pool.QueryRow(ctx, `
		SELECT COALESCE(SUM(amount), 0) FROM investment_payments
		WHERE payment_date BETWEEN $1 AND $2
	`, monthStart, monthEnd).Scan(&summary.TotalInvestmentPaid); err != nil {
		return nil, fmt.Errorf("summing investment payments: %w", err)
	}

	// Debt totals across all loans (not just this month)
	if err := r.pool.QueryRow(ctx, `
		SELECT COALESCE(SUM(outstanding), 0), COALESCE(SUM(principal - outstanding), 0)
		FROM loans
	`).Scan(&summary.TotalOutstandingDebt, &summary.TotalPaidOffDebt); err != nil {
		return nil, fmt.Errorf("summing debt totals: %w", err)
	}

	// EMI paid/total count this month, for the dashboard ring chart
	if err := r.pool.QueryRow(ctx, `
		SELECT COUNT(*) FROM loan_payments
		WHERE type = 'emi' AND payment_date BETWEEN $1 AND $2
	`, monthStart, monthEnd).Scan(&summary.EMIsPaidCount); err != nil {
		return nil, fmt.Errorf("counting emis paid: %w", err)
	}
	if err := r.pool.QueryRow(ctx, `
		SELECT COUNT(*) FROM loans WHERE status IN ('active', 'foreclose_imminent')
	`).Scan(&summary.EMIsTotalCount); err != nil {
		return nil, fmt.Errorf("counting active loans: %w", err)
	}

	summary.NetSavings = summary.TotalIncome - summary.TotalExpenses -
		summary.TotalEMIPaid - summary.TotalInvestmentPaid

	return summary, nil
}

// RefreshMonthlySummary recomputes and upserts the current month's row into
// the monthly_summary table. Call this after any write that affects the
// dashboard (a payment, an expense, an income entry) if/when you switch the
// dashboard read to the precomputed table for performance.
func (r *SummaryRepository) RefreshMonthlySummary(ctx context.Context) error {
	summary, err := r.GetDashboardSummary(ctx)
	if err != nil {
		return fmt.Errorf("computing summary to refresh: %w", err)
	}

	_, err = r.pool.Exec(ctx, `
		INSERT INTO monthly_summary (
			month, total_income, total_expenses, total_emi_paid,
			total_investment_paid, net_savings, total_outstanding_debt, updated_at
		) VALUES ($1, $2, $3, $4, $5, $6, $7, now())
		ON CONFLICT (month) DO UPDATE SET
			total_income = EXCLUDED.total_income,
			total_expenses = EXCLUDED.total_expenses,
			total_emi_paid = EXCLUDED.total_emi_paid,
			total_investment_paid = EXCLUDED.total_investment_paid,
			net_savings = EXCLUDED.net_savings,
			total_outstanding_debt = EXCLUDED.total_outstanding_debt,
			updated_at = now()
	`, summary.Month, summary.TotalIncome, summary.TotalExpenses, summary.TotalEMIPaid,
		summary.TotalInvestmentPaid, summary.NetSavings, summary.TotalOutstandingDebt)
	if err != nil {
		return fmt.Errorf("upserting monthly summary: %w", err)
	}
	return nil
}
