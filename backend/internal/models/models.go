package models

import (
	"time"

	"github.com/google/uuid"
)

// ---------------------------------------------------------------------------
// Income
// ---------------------------------------------------------------------------

type IncomeSource struct {
	ID          uuid.UUID  `json:"id"`
	Name        string     `json:"name"`
	Type        string     `json:"type"` // "recurring" | "adhoc"
	Amount      *float64   `json:"amount,omitempty"`
	DayOfMonth  *int       `json:"day_of_month,omitempty"`
	Active      bool       `json:"active"`
	CreatedAt   time.Time  `json:"created_at"`
	UpdatedAt   time.Time  `json:"updated_at"`
}

type IncomeEntry struct {
	ID        uuid.UUID `json:"id"`
	SourceID  uuid.UUID `json:"source_id"`
	Amount    float64   `json:"amount"`
	EntryDate time.Time `json:"entry_date"`
	Status    string    `json:"status"` // "received" | "pending"
	Note      *string   `json:"note,omitempty"`
	CreatedAt time.Time `json:"created_at"`
}

// ---------------------------------------------------------------------------
// Loans
// ---------------------------------------------------------------------------

type Loan struct {
	ID               uuid.UUID  `json:"id"`
	Lender           string     `json:"lender"`
	Principal        float64    `json:"principal"`
	Outstanding      float64    `json:"outstanding"`
	EMIAmount        float64    `json:"emi_amount"`
	EMIsRemaining    int        `json:"emis_remaining"`
	InterestRate     *float64   `json:"interest_rate,omitempty"`
	ForecloseAmount  *float64   `json:"foreclose_amount,omitempty"`
	Status           string     `json:"status"` // "active" | "foreclose_imminent" | "cleared"
	StartDate        time.Time  `json:"start_date"`
	NextDueDate      *time.Time `json:"next_due_date,omitempty"`
	CreatedAt        time.Time  `json:"created_at"`
	UpdatedAt        time.Time  `json:"updated_at"`
}

type LoanPayment struct {
	ID          uuid.UUID `json:"id"`
	LoanID      uuid.UUID `json:"loan_id"`
	Amount      float64   `json:"amount"`
	PaymentDate time.Time `json:"payment_date"`
	Type        string    `json:"type"` // "emi" | "foreclose"
	Note        *string   `json:"note,omitempty"`
	CreatedAt   time.Time `json:"created_at"`
}

// MarkEMIPaidRequest is the body for POST /api/loans/{id}/mark-paid.
type MarkEMIPaidRequest struct {
	Amount      *float64 `json:"amount,omitempty"`       // defaults to loan's emi_amount if omitted
	PaymentDate *string  `json:"payment_date,omitempty"` // defaults to today, format YYYY-MM-DD
	Note        *string  `json:"note,omitempty"`
}

// ForecloseLoanRequest is the body for POST /api/loans/{id}/foreclose.
type ForecloseLoanRequest struct {
	AmountPaid  float64 `json:"amount_paid"`
	PaymentDate *string `json:"payment_date,omitempty"`
	Note        *string `json:"note,omitempty"`
}

// ---------------------------------------------------------------------------
// Investments
// ---------------------------------------------------------------------------

type Investment struct {
	ID             uuid.UUID `json:"id"`
	Name           string    `json:"name"`
	Type           string    `json:"type"` // "sip" | "pli" | "rd" | "other"
	MonthlyAmount  float64   `json:"monthly_amount"`
	DayOfMonth     *int      `json:"day_of_month,omitempty"`
	StartDate      time.Time `json:"start_date"`
	TotalInvested  float64   `json:"total_invested"`
	CurrentValue   *float64  `json:"current_value,omitempty"`
	Status         string    `json:"status"` // "active" | "paused" | "matured"
	CreatedAt      time.Time `json:"created_at"`
	UpdatedAt      time.Time `json:"updated_at"`
}

type InvestmentPayment struct {
	ID           uuid.UUID `json:"id"`
	InvestmentID uuid.UUID `json:"investment_id"`
	Amount       float64   `json:"amount"`
	PaymentDate  time.Time `json:"payment_date"`
	Note         *string   `json:"note,omitempty"`
	CreatedAt    time.Time `json:"created_at"`
}

type MarkInvestmentPaidRequest struct {
	Amount      *float64 `json:"amount,omitempty"` // defaults to monthly_amount if omitted
	PaymentDate *string  `json:"payment_date,omitempty"`
	Note        *string  `json:"note,omitempty"`
}

// ---------------------------------------------------------------------------
// Expenses
// ---------------------------------------------------------------------------

type ExpenseCategory struct {
	ID   uuid.UUID `json:"id"`
	Name string    `json:"name"`
}

type Expense struct {
	ID           uuid.UUID  `json:"id"`
	CategoryID   *uuid.UUID `json:"category_id,omitempty"`
	CategoryName *string    `json:"category_name,omitempty"` // populated on read via join
	Amount       float64    `json:"amount"`
	ExpenseDate  time.Time  `json:"expense_date"`
	PaymentMode  string     `json:"payment_mode"` // "upi" | "card" | "cash" | "bank_transfer" | "other"
	Note         *string    `json:"note,omitempty"`
	ReceiptURL   *string    `json:"receipt_url,omitempty"`
	CreatedAt    time.Time  `json:"created_at"`
}

// CreateExpenseRequest is the body for POST /api/expenses.
type CreateExpenseRequest struct {
	CategoryID  *uuid.UUID `json:"category_id,omitempty"`
	Amount      float64    `json:"amount"`
	ExpenseDate string     `json:"expense_date"` // YYYY-MM-DD
	PaymentMode string     `json:"payment_mode"`
	Note        *string    `json:"note,omitempty"`
	ReceiptURL  *string    `json:"receipt_url,omitempty"`
}

// ---------------------------------------------------------------------------
// Dashboard summary
// ---------------------------------------------------------------------------

type DashboardSummary struct {
	Month                 string  `json:"month"` // YYYY-MM-01
	TotalIncome           float64 `json:"total_income"`
	TotalExpenses         float64 `json:"total_expenses"`
	TotalEMIPaid          float64 `json:"total_emi_paid"`
	TotalEMIDue           float64 `json:"total_emi_due"`
	TotalInvestmentPaid   float64 `json:"total_investment_paid"`
	NetSavings            float64 `json:"net_savings"`
	TotalOutstandingDebt  float64 `json:"total_outstanding_debt"`
	TotalPaidOffDebt      float64 `json:"total_paid_off_debt"`
	EMIsPaidCount         int     `json:"emis_paid_count"`
	EMIsTotalCount        int     `json:"emis_total_count"`
}
