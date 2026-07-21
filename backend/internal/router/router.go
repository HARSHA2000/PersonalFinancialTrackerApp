package router

import (
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
	"github.com/go-chi/cors"

	"github.com/harsha/finance-tracker-backend/internal/handlers"
)

type Handlers struct {
	Loan          *handlers.LoanHandler
	Investment    *handlers.InvestmentHandler
	Expense       *handlers.ExpenseHandler
	Income        *handlers.IncomeHandler
	Dashboard     *handlers.DashboardHandler
	ReceiptScan   *handlers.ReceiptScanHandler
}

// New builds the full HTTP router. Route shape (v1, prefixed under /api):
//
//	GET    /api/dashboard/summary
//
//	GET    /api/loans
//	POST   /api/loans
//	GET    /api/loans/{id}
//	POST   /api/loans/{id}/mark-paid
//	POST   /api/loans/{id}/foreclose
//	GET    /api/loans/{id}/payments
//
//	GET    /api/investments
//	POST   /api/investments
//	GET    /api/investments/{id}
//	POST   /api/investments/{id}/mark-paid
//	GET    /api/investments/{id}/payments
//
//	GET    /api/expenses
//	POST   /api/expenses
//	DELETE /api/expenses/{id}
//	GET    /api/expenses/categories
//	POST   /api/expenses/scan          (multipart image upload)
//
//	GET    /api/income/sources
//	POST   /api/income/sources
//	POST   /api/income/entries
func New(h Handlers) http.Handler {
	r := chi.NewRouter()

	r.Use(middleware.RequestID)
	r.Use(middleware.RealIP)
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)
	r.Use(middleware.Timeout(30 * time.Second))

	// Permissive CORS for local development — the Flutter app running on an
	// emulator/simulator/web origin needs this to call the API directly.
	// Tighten AllowedOrigins before shipping to production.
	r.Use(cors.Handler(cors.Options{
		AllowedOrigins:   []string{"*"},
		AllowedMethods:   []string{"GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"},
		AllowedHeaders:   []string{"Accept", "Authorization", "Content-Type"},
		ExposedHeaders:   []string{"Link"},
		AllowCredentials: false,
		MaxAge:           300,
	}))

	r.Get("/healthz", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok"))
	})

	r.Route("/api", func(api chi.Router) {
		api.Route("/dashboard", func(d chi.Router) {
			d.Get("/summary", h.Dashboard.GetSummary)
		})

		api.Route("/loans", func(loans chi.Router) {
			loans.Get("/", h.Loan.List)
			loans.Post("/", h.Loan.Create)
			loans.Route("/{id}", func(loan chi.Router) {
				loan.Get("/", h.Loan.Get)
				loan.Post("/mark-paid", h.Loan.MarkEMIPaid)
				loan.Post("/foreclose", h.Loan.Foreclose)
				loan.Get("/payments", h.Loan.ListPayments)
			})
		})

		api.Route("/investments", func(inv chi.Router) {
			inv.Get("/", h.Investment.List)
			inv.Post("/", h.Investment.Create)
			inv.Route("/{id}", func(single chi.Router) {
				single.Get("/", h.Investment.Get)
				single.Post("/mark-paid", h.Investment.MarkPaid)
				single.Get("/payments", h.Investment.ListPayments)
			})
		})

		api.Route("/expenses", func(exp chi.Router) {
			exp.Get("/", h.Expense.List)
			exp.Post("/", h.Expense.Create)
			exp.Get("/categories", h.Expense.ListCategories)
			exp.Post("/scan", h.ReceiptScan.Scan)
			exp.Delete("/{id}", h.Expense.Delete)
		})

		api.Route("/income", func(income chi.Router) {
			income.Get("/sources", h.Income.ListSources)
			income.Post("/sources", h.Income.CreateSource)
			income.Post("/entries", h.Income.CreateEntry)
		})
	})

	return r
}
