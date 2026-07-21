package main

import (
	"log"
	"net/http"

	"github.com/harsha/finance-tracker-backend/internal/config"
	"github.com/harsha/finance-tracker-backend/internal/db"
	"github.com/harsha/finance-tracker-backend/internal/handlers"
	"github.com/harsha/finance-tracker-backend/internal/repository"
	"github.com/harsha/finance-tracker-backend/internal/router"
)

func main() {
	cfg := config.Load()

	pool, err := db.NewPool(cfg)
	if err != nil {
		log.Fatalf("failed to connect to database: %v", err)
	}
	defer pool.Close()
	log.Println("connected to database")

	// Repositories (data access)
	loanRepo := repository.NewLoanRepository(pool)
	investmentRepo := repository.NewInvestmentRepository(pool)
	expenseRepo := repository.NewExpenseRepository(pool)
	incomeRepo := repository.NewIncomeRepository(pool)
	summaryRepo := repository.NewSummaryRepository(pool)

	// Handlers (HTTP layer)
	h := router.Handlers{
		Loan:        handlers.NewLoanHandler(loanRepo),
		Investment:  handlers.NewInvestmentHandler(investmentRepo),
		Expense:     handlers.NewExpenseHandler(expenseRepo),
		Income:      handlers.NewIncomeHandler(incomeRepo),
		Dashboard:   handlers.NewDashboardHandler(summaryRepo),
		ReceiptScan: handlers.NewReceiptScanHandler(),
	}

	r := router.New(h)

	addr := ":" + cfg.AppPort
	log.Printf("finance-tracker-backend listening on %s", addr)
	if err := http.ListenAndServe(addr, r); err != nil {
		log.Fatalf("server error: %v", err)
	}
}
