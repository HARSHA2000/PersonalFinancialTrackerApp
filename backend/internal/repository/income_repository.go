package repository

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/harsha/finance-tracker-backend/internal/models"
)

type IncomeRepository struct {
	pool *pgxpool.Pool
}

func NewIncomeRepository(pool *pgxpool.Pool) *IncomeRepository {
	return &IncomeRepository{pool: pool}
}

func (r *IncomeRepository) ListSources(ctx context.Context) ([]models.IncomeSource, error) {
	rows, err := r.pool.Query(ctx, `
		SELECT id, name, type, amount, day_of_month, active, created_at, updated_at
		FROM income_sources
		ORDER BY active DESC, name ASC
	`)
	if err != nil {
		return nil, fmt.Errorf("listing income sources: %w", err)
	}
	defer rows.Close()

	var sources []models.IncomeSource
	for rows.Next() {
		var s models.IncomeSource
		if err := rows.Scan(&s.ID, &s.Name, &s.Type, &s.Amount, &s.DayOfMonth, &s.Active, &s.CreatedAt, &s.UpdatedAt); err != nil {
			return nil, fmt.Errorf("scanning income source row: %w", err)
		}
		sources = append(sources, s)
	}
	return sources, rows.Err()
}

func (r *IncomeRepository) CreateSource(ctx context.Context, s models.IncomeSource) (*models.IncomeSource, error) {
	err := r.pool.QueryRow(ctx, `
		INSERT INTO income_sources (name, type, amount, day_of_month, active)
		VALUES ($1, $2, $3, $4, $5)
		RETURNING id, created_at, updated_at
	`, s.Name, s.Type, s.Amount, s.DayOfMonth, s.Active,
	).Scan(&s.ID, &s.CreatedAt, &s.UpdatedAt)
	if err != nil {
		return nil, fmt.Errorf("creating income source: %w", err)
	}
	return &s, nil
}

func (r *IncomeRepository) CreateEntry(ctx context.Context, e models.IncomeEntry) (*models.IncomeEntry, error) {
	err := r.pool.QueryRow(ctx, `
		INSERT INTO income_entries (source_id, amount, entry_date, status, note)
		VALUES ($1, $2, $3, $4, $5)
		RETURNING id, created_at
	`, e.SourceID, e.Amount, e.EntryDate, e.Status, e.Note,
	).Scan(&e.ID, &e.CreatedAt)
	if err != nil {
		return nil, fmt.Errorf("creating income entry: %w", err)
	}
	return &e, nil
}

func (r *IncomeRepository) ListEntriesBySource(ctx context.Context, sourceID string) ([]models.IncomeEntry, error) {
	rows, err := r.pool.Query(ctx, `
		SELECT id, source_id, amount, entry_date, status, note, created_at
		FROM income_entries
		WHERE source_id = $1
		ORDER BY entry_date DESC
	`, sourceID)
	if err != nil {
		return nil, fmt.Errorf("listing income entries: %w", err)
	}
	defer rows.Close()

	var entries []models.IncomeEntry
	for rows.Next() {
		var e models.IncomeEntry
		if err := rows.Scan(&e.ID, &e.SourceID, &e.Amount, &e.EntryDate, &e.Status, &e.Note, &e.CreatedAt); err != nil {
			return nil, fmt.Errorf("scanning income entry row: %w", err)
		}
		entries = append(entries, e)
	}
	return entries, rows.Err()
}
