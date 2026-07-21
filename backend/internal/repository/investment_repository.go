package repository

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/harsha/finance-tracker-backend/internal/models"
)

type InvestmentRepository struct {
	pool *pgxpool.Pool
}

func NewInvestmentRepository(pool *pgxpool.Pool) *InvestmentRepository {
	return &InvestmentRepository{pool: pool}
}

func (r *InvestmentRepository) List(ctx context.Context) ([]models.Investment, error) {
	rows, err := r.pool.Query(ctx, `
		SELECT id, name, type, monthly_amount, day_of_month, start_date,
		       total_invested, current_value, status, created_at, updated_at
		FROM investments
		ORDER BY status ASC, name ASC
	`)
	if err != nil {
		return nil, fmt.Errorf("listing investments: %w", err)
	}
	defer rows.Close()

	var investments []models.Investment
	for rows.Next() {
		var inv models.Investment
		if err := rows.Scan(
			&inv.ID, &inv.Name, &inv.Type, &inv.MonthlyAmount, &inv.DayOfMonth, &inv.StartDate,
			&inv.TotalInvested, &inv.CurrentValue, &inv.Status, &inv.CreatedAt, &inv.UpdatedAt,
		); err != nil {
			return nil, fmt.Errorf("scanning investment row: %w", err)
		}
		investments = append(investments, inv)
	}
	return investments, rows.Err()
}

func (r *InvestmentRepository) GetByID(ctx context.Context, id uuid.UUID) (*models.Investment, error) {
	var inv models.Investment
	err := r.pool.QueryRow(ctx, `
		SELECT id, name, type, monthly_amount, day_of_month, start_date,
		       total_invested, current_value, status, created_at, updated_at
		FROM investments WHERE id = $1
	`, id).Scan(
		&inv.ID, &inv.Name, &inv.Type, &inv.MonthlyAmount, &inv.DayOfMonth, &inv.StartDate,
		&inv.TotalInvested, &inv.CurrentValue, &inv.Status, &inv.CreatedAt, &inv.UpdatedAt,
	)
	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("getting investment: %w", err)
	}
	return &inv, nil
}

func (r *InvestmentRepository) Create(ctx context.Context, inv models.Investment) (*models.Investment, error) {
	err := r.pool.QueryRow(ctx, `
		INSERT INTO investments (name, type, monthly_amount, day_of_month, start_date,
		                          total_invested, current_value, status)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
		RETURNING id, created_at, updated_at
	`,
		inv.Name, inv.Type, inv.MonthlyAmount, inv.DayOfMonth, inv.StartDate,
		inv.TotalInvested, inv.CurrentValue, inv.Status,
	).Scan(&inv.ID, &inv.CreatedAt, &inv.UpdatedAt)
	if err != nil {
		return nil, fmt.Errorf("creating investment: %w", err)
	}
	return &inv, nil
}

// MarkPaid records a contribution and adds it to total_invested atomically.
func (r *InvestmentRepository) MarkPaid(ctx context.Context, investmentID uuid.UUID, amount float64, paymentDate time.Time, note *string) error {
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("beginning transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	if _, err := tx.Exec(ctx, `
		INSERT INTO investment_payments (investment_id, amount, payment_date, note)
		VALUES ($1, $2, $3, $4)
	`, investmentID, amount, paymentDate, note); err != nil {
		return fmt.Errorf("inserting investment payment: %w", err)
	}

	tag, err := tx.Exec(ctx, `
		UPDATE investments
		SET total_invested = total_invested + $2
		WHERE id = $1
	`, investmentID, amount)
	if err != nil {
		return fmt.Errorf("updating investment after payment: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return fmt.Errorf("investment %s not found", investmentID)
	}

	return tx.Commit(ctx)
}

func (r *InvestmentRepository) ListPayments(ctx context.Context, investmentID uuid.UUID) ([]models.InvestmentPayment, error) {
	rows, err := r.pool.Query(ctx, `
		SELECT id, investment_id, amount, payment_date, note, created_at
		FROM investment_payments
		WHERE investment_id = $1
		ORDER BY payment_date DESC
	`, investmentID)
	if err != nil {
		return nil, fmt.Errorf("listing investment payments: %w", err)
	}
	defer rows.Close()

	var payments []models.InvestmentPayment
	for rows.Next() {
		var p models.InvestmentPayment
		if err := rows.Scan(&p.ID, &p.InvestmentID, &p.Amount, &p.PaymentDate, &p.Note, &p.CreatedAt); err != nil {
			return nil, fmt.Errorf("scanning investment payment row: %w", err)
		}
		payments = append(payments, p)
	}
	return payments, rows.Err()
}
