package handlers

import (
	"encoding/json"
	"net/http"
	"time"

	"github.com/harsha/finance-tracker-backend/internal/models"
	"github.com/harsha/finance-tracker-backend/internal/repository"
)

type IncomeHandler struct {
	repo *repository.IncomeRepository
}

func NewIncomeHandler(repo *repository.IncomeRepository) *IncomeHandler {
	return &IncomeHandler{repo: repo}
}

func (h *IncomeHandler) ListSources(w http.ResponseWriter, r *http.Request) {
	sources, err := h.repo.ListSources(r.Context())
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, sources)
}

func (h *IncomeHandler) CreateSource(w http.ResponseWriter, r *http.Request) {
	var s models.IncomeSource
	if err := json.NewDecoder(r.Body).Decode(&s); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}
	s.Active = true
	created, err := h.repo.CreateSource(r.Context(), s)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusCreated, created)
}

type createIncomeEntryRequest struct {
	SourceID  string  `json:"source_id"`
	Amount    float64 `json:"amount"`
	EntryDate string  `json:"entry_date"` // YYYY-MM-DD
	Status    string  `json:"status,omitempty"`
	Note      *string `json:"note,omitempty"`
}

func (h *IncomeHandler) CreateEntry(w http.ResponseWriter, r *http.Request) {
	var req createIncomeEntryRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeError(w, http.StatusBadRequest, "invalid request body")
		return
	}

	sourceID, err := parseUUID(req.SourceID)
	if err != nil {
		writeError(w, http.StatusBadRequest, "invalid source_id")
		return
	}

	entryDate, err := time.Parse("2006-01-02", req.EntryDate)
	if err != nil {
		writeError(w, http.StatusBadRequest, "entry_date must be YYYY-MM-DD")
		return
	}

	status := req.Status
	if status == "" {
		status = "received"
	}

	entry := models.IncomeEntry{
		SourceID:  sourceID,
		Amount:    req.Amount,
		EntryDate: entryDate,
		Status:    status,
		Note:      req.Note,
	}

	created, err := h.repo.CreateEntry(r.Context(), entry)
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusCreated, created)
}
