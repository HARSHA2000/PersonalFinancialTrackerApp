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

type LoanRepository struct {
	pool *pgxpool.Pool
}

func NewLoanRepository(pool *pgxpool.Pool) *LoanRepository {
	return &LoanRepository{pool: pool}
}

func (r *LoanRepository) List(ctx context.Context) ([]models.Loan, error) {
	rows, err := r.pool.Query(ctx, `
		SELECT id, lender, principal, outstanding, emi_amount, emis_remaining,
		       interest_rate, foreclose_amount, status, start_date, next_due_date,
		       created_at, updated_at
		FROM loans
		ORDER BY status ASC, next_due_date ASC NULLS LAST
	`)
	if err != nil {
		return nil, fmt.Errorf("listing loans: %w", err)
	}
	defer rows.Close()

	var loans []models.Loan
	for rows.Next() {
		var l models.Loan
		if err := rows.Scan(
			&l.ID, &l.Lender, &l.Principal, &l.Outstanding, &l.EMIAmount, &l.EMIsRemaining,
			&l.InterestRate, &l.ForecloseAmount, &l.Status, &l.StartDate, &l.NextDueDate,
			&l.CreatedAt, &l.UpdatedAt,
		); err != nil {
			return nil, fmt.Errorf("scanning loan row: %w", err)
		}
		loans = append(loans, l)
	}
	return loans, rows.Err()
}

func (r *LoanRepository) GetByID(ctx context.Context, id uuid.UUID) (*models.Loan, error) {
	var l models.Loan
	err := r.pool.QueryRow(ctx, `
		SELECT id, lender, principal, outstanding, emi_amount, emis_remaining,
		       interest_rate, foreclose_amount, status, start_date, next_due_date,
		       created_at, updated_at
		FROM loans WHERE id = $1
	`, id).Scan(
		&l.ID, &l.Lender, &l.Principal, &l.Outstanding, &l.EMIAmount, &l.EMIsRemaining,
		&l.InterestRate, &l.ForecloseAmount, &l.Status, &l.StartDate, &l.NextDueDate,
		&l.CreatedAt, &l.UpdatedAt,
	)
	if err == pgx.ErrNoRows {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("getting loan: %w", err)
	}
	return &l, nil
}

func (r *LoanRepository) Create(ctx context.Context, l models.Loan) (*models.Loan, error) {
	err := r.pool.QueryRow(ctx, `
		INSERT INTO loans (lender, principal, outstanding, emi_amount, emis_remaining,
		                    interest_rate, foreclose_amount, status, start_date, next_due_date)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
		RETURNING id, created_at, updated_at
	`,
		l.Lender, l.Principal, l.Outstanding, l.EMIAmount, l.EMIsRemaining,
		l.InterestRate, l.ForecloseAmount, l.Status, l.StartDate, l.NextDueDate,
	).Scan(&l.ID, &l.CreatedAt, &l.UpdatedAt)
	if err != nil {
		return nil, fmt.Errorf("creating loan: %w", err)
	}
	return &l, nil
}

// MarkEMIPaid records a payment and decrements the loan's outstanding
// balance / EMIs remaining atomically, so a crash mid-update can never
// leave the loan and its payment history out of sync.
func (r *LoanRepository) MarkEMIPaid(ctx context.Context, loanID uuid.UUID, amount float64, paymentDate time.Time, note *string) error {
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("beginning transaction: %w", err)
	}
	defer tx.Rollback(ctx) // no-op if committed

	if _, err := tx.Exec(ctx, `
		INSERT INTO loan_payments (loan_id, amount, payment_date, type, note)
		VALUES ($1, $2, $3, 'emi', $4)
	`, loanID, amount, paymentDate, note); err != nil {
		return fmt.Errorf("inserting loan payment: %w", err)
	}

	tag, err := tx.Exec(ctx, `
		UPDATE loans
		SET outstanding = GREATEST(outstanding - $2, 0),
		    emis_remaining = GREATEST(emis_remaining - 1, 0),
		    status = CASE WHEN emis_remaining - 1 <= 0 THEN 'cleared' ELSE status END
		WHERE id = $1
	`, loanID, amount)
	if err != nil {
		return fmt.Errorf("updating loan after payment: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return fmt.Errorf("loan %s not found", loanID)
	}

	return tx.Commit(ctx)
}

// Foreclose closes a loan out early: records the actual amount paid,
// zeroes the outstanding balance, and flips status to cleared.
func (r *LoanRepository) Foreclose(ctx context.Context, loanID uuid.UUID, amountPaid float64, paymentDate time.Time, note *string) error {
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return fmt.Errorf("beginning transaction: %w", err)
	}
	defer tx.Rollback(ctx)

	if _, err := tx.Exec(ctx, `
		INSERT INTO loan_payments (loan_id, amount, payment_date, type, note)
		VALUES ($1, $2, $3, 'foreclose', $4)
	`, loanID, amountPaid, paymentDate, note); err != nil {
		return fmt.Errorf("inserting foreclose payment: %w", err)
	}

	tag, err := tx.Exec(ctx, `
		UPDATE loans
		SET outstanding = 0, emis_remaining = 0, status = 'cleared'
		WHERE id = $1
	`, loanID)
	if err != nil {
		return fmt.Errorf("updating loan after foreclose: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return fmt.Errorf("loan %s not found", loanID)
	}

	return tx.Commit(ctx)
}

func (r *LoanRepository) ListPayments(ctx context.Context, loanID uuid.UUID) ([]models.LoanPayment, error) {
	rows, err := r.pool.Query(ctx, `
		SELECT id, loan_id, amount, payment_date, type, note, created_at
		FROM loan_payments
		WHERE loan_id = $1
		ORDER BY payment_date DESC
	`, loanID)
	if err != nil {
		return nil, fmt.Errorf("listing loan payments: %w", err)
	}
	defer rows.Close()

	var payments []models.LoanPayment
	for rows.Next() {
		var p models.LoanPayment
		if err := rows.Scan(&p.ID, &p.LoanID, &p.Amount, &p.PaymentDate, &p.Type, &p.Note, &p.CreatedAt); err != nil {
			return nil, fmt.Errorf("scanning loan payment row: %w", err)
		}
		payments = append(payments, p)
	}
	return payments, rows.Err()
}
