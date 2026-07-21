package repository

import (
	"context"
	"fmt"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/harsha/finance-tracker-backend/internal/models"
)

type ExpenseRepository struct {
	pool *pgxpool.Pool
}

func NewExpenseRepository(pool *pgxpool.Pool) *ExpenseRepository {
	return &ExpenseRepository{pool: pool}
}

func (r *ExpenseRepository) ListCategories(ctx context.Context) ([]models.ExpenseCategory, error) {
	rows, err := r.pool.Query(ctx, `SELECT id, name FROM expense_categories ORDER BY name ASC`)
	if err != nil {
		return nil, fmt.Errorf("listing expense categories: %w", err)
	}
	defer rows.Close()

	var categories []models.ExpenseCategory
	for rows.Next() {
		var c models.ExpenseCategory
		if err := rows.Scan(&c.ID, &c.Name); err != nil {
			return nil, fmt.Errorf("scanning category row: %w", err)
		}
		categories = append(categories, c)
	}
	return categories, rows.Err()
}

// List returns expenses within [from, to] (inclusive), most recent first.
// Pass zero time.Time values to skip that bound.
func (r *ExpenseRepository) List(ctx context.Context, from, to time.Time) ([]models.Expense, error) {
	query := `
		SELECT e.id, e.category_id, c.name, e.amount, e.expense_date,
		       e.payment_mode, e.note, e.receipt_url, e.created_at
		FROM expenses e
		LEFT JOIN expense_categories c ON c.id = e.category_id
		WHERE ($1::date IS NULL OR e.expense_date >= $1)
		  AND ($2::date IS NULL OR e.expense_date <= $2)
		ORDER BY e.expense_date DESC, e.created_at DESC
	`
	var fromArg, toArg any
	if !from.IsZero() {
		fromArg = from
	}
	if !to.IsZero() {
		toArg = to
	}

	rows, err := r.pool.Query(ctx, query, fromArg, toArg)
	if err != nil {
		return nil, fmt.Errorf("listing expenses: %w", err)
	}
	defer rows.Close()

	var expenses []models.Expense
	for rows.Next() {
		var e models.Expense
		if err := rows.Scan(
			&e.ID, &e.CategoryID, &e.CategoryName, &e.Amount, &e.ExpenseDate,
			&e.PaymentMode, &e.Note, &e.ReceiptURL, &e.CreatedAt,
		); err != nil {
			return nil, fmt.Errorf("scanning expense row: %w", err)
		}
		expenses = append(expenses, e)
	}
	return expenses, rows.Err()
}

func (r *ExpenseRepository) Create(ctx context.Context, e models.Expense) (*models.Expense, error) {
	err := r.pool.QueryRow(ctx, `
		INSERT INTO expenses (category_id, amount, expense_date, payment_mode, note, receipt_url)
		VALUES ($1, $2, $3, $4, $5, $6)
		RETURNING id, created_at
	`, e.CategoryID, e.Amount, e.ExpenseDate, e.PaymentMode, e.Note, e.ReceiptURL,
	).Scan(&e.ID, &e.CreatedAt)
	if err != nil {
		return nil, fmt.Errorf("creating expense: %w", err)
	}
	return &e, nil
}

func (r *ExpenseRepository) Delete(ctx context.Context, id uuid.UUID) error {
	tag, err := r.pool.Exec(ctx, `DELETE FROM expenses WHERE id = $1`, id)
	if err != nil {
		return fmt.Errorf("deleting expense: %w", err)
	}
	if tag.RowsAffected() == 0 {
		return fmt.Errorf("expense %s not found", id)
	}
	return nil
}
