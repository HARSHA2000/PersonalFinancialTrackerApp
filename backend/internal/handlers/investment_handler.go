package handlers

import (
	"encoding/json"
	"net/http"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"github.com/harsha/finance-tracker-backend/internal/models"
	"github.com/harsha/finance-tracker-backend/internal/repository"
)

type InvestmentHandler struct {
	repo *repository.InvestmentRepository
}

func NewInvestmentHandler(repo *repository.InvestmentRepository) *InvestmentHandler {
	return &InvestmentHandler{repo: repo}
}

func (h *InvestmentHandler) List(w http.ResponseWriter, r *http.Request) {
	investments, err := h.repo.List(r.Context())
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, investments)
}

func (h *InvestmentHandler) Get(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeError(w, http.StatusBadRequest, "invalid investment id")
		return
	}
	inv, err := h.repo.GetByID(r.Context(), id)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	if inv == nil {
		writeError(w, http.StatusNotFound, "investment not found")
		return
	}
	writeJSON(w, http.StatusOK, inv)
}

func (h *InvestmentHandler) Create(w http.ResponseWriter, r *http.Request) {
	var inv models.Investment
	if err := json.NewDecoder(r.Body).Decode(&inv); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	if inv.Status == "" {
		inv.Status = "active"
	}
	if inv.Type == "" {
		inv.Type = "other"
	}
	created, err := h.repo.Create(r.Context(), inv)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusCreated, created)
}

func (h *InvestmentHandler) MarkPaid(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeError(w, http.StatusBadRequest, "invalid investment id")
		return
	}

	var req models.MarkInvestmentPaidRequest
	_ = json.NewDecoder(r.Body).Decode(&req)

	inv, err := h.repo.GetByID(r.Context(), id)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	if inv == nil {
		writeError(w, http.StatusNotFound, "investment not found")
		return
	}

	amount := inv.MonthlyAmount
	if req.Amount != nil {
		amount = *req.Amount
	}

	paymentDate := time.Now()
	if req.PaymentDate != nil {
		parsed, err := time.Parse("2006-01-02", *req.PaymentDate)
		if err != nil {
			writeError(w, http.StatusBadRequest, "payment_date must be YYYY-MM-DD")
			return
		}
		paymentDate = parsed
	}

	if err := h.repo.MarkPaid(r.Context(), id, amount, paymentDate, req.Note); err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}

	updated, err := h.repo.GetByID(r.Context(), id)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, updated)
}

func (h *InvestmentHandler) ListPayments(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeError(w, http.StatusBadRequest, "invalid investment id")
		return
	}
	payments, err := h.repo.ListPayments(r.Context(), id)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, payments)
}
