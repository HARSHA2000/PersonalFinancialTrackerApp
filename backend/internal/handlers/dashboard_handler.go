package handlers

import (
	"net/http"

	"github.com/harsha/finance-tracker-backend/internal/repository"
)

type DashboardHandler struct {
	repo *repository.SummaryRepository
}

func NewDashboardHandler(repo *repository.SummaryRepository) *DashboardHandler {
	return &DashboardHandler{repo: repo}
}

func (h *DashboardHandler) GetSummary(w http.ResponseWriter, r *http.Request) {
	summary, err := h.repo.GetDashboardSummary(r.Context())
	if err != nil {
		writeError(w, http.StatusInternalServerError, err.Error())
		return
	}
	writeJSON(w, http.StatusOK, summary)
}
