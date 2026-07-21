package handlers

import (
	"net/http"
	"time"
)

// ReceiptScanHandler backs the "scan receipt" flow in the app: the client
// uploads a photo/screenshot of a payment, and this endpoint returns
// pre-filled fields (amount, date, payment mode) for the user to review
// before saving as an expense.
//
// IMPORTANT: this is a stub. It accepts the uploaded image and returns a
// fixed shape of *plausible* fields rather than actually reading the image,
// because OCR needs either a cloud vision API (Google Cloud Vision, AWS
// Textract, Azure Document Intelligence) or a local OCR engine (Tesseract)
// wired in — a decision better made deliberately than baked in here.
//
// To wire in real OCR:
//  1. Pick a provider and add its SDK/client as a dependency.
//  2. Replace the body of Scan() below: send r.MultipartForm's file bytes
//     to the OCR provider, parse the returned text for an amount (regex for
//     currency patterns), a date, and any UPI/card reference indicating
//     payment mode.
//  3. Keep the response shape (ScanResult) the same so the Flutter client
//     doesn't need to change.
type ReceiptScanHandler struct{}

func NewReceiptScanHandler() *ReceiptScanHandler {
	return &ReceiptScanHandler{}
}

type ScanResult struct {
	Amount      *float64 `json:"amount,omitempty"`
	Date        *string  `json:"date,omitempty"` // YYYY-MM-DD
	PaymentMode *string  `json:"payment_mode,omitempty"`
	Confidence  string   `json:"confidence"` // "stub" until real OCR is wired in
}

func (h *ReceiptScanHandler) Scan(w http.ResponseWriter, r *http.Request) {
	// 10 MB max upload, matching the frontend's compressed image size.
	if err := r.ParseMultipartForm(10 << 20); err != nil {
		writeError(w, http.StatusBadRequest, "could not parse uploaded image: "+err.Error())
		return
	}
	file, _, err := r.FormFile("receipt")
	if err != nil {
		writeError(w, http.StatusBadRequest, "missing 'receipt' file field")
		return
	}
	defer file.Close()

	// --- stub result — replace with real OCR extraction (see comment above) ---
	today := time.Now().Format("2006-01-02")
	amount := 0.0
	mode := "upi"
	writeJSON(w, http.StatusOK, ScanResult{
		Amount:      &amount,
		Date:        &today,
		PaymentMode: &mode,
		Confidence:  "stub",
	})
}
