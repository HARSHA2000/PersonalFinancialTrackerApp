import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'api_client.dart';

/// Typed wrapper around [ApiClient] — every screen talks to this, never to
/// ApiClient or raw JSON directly.
class FinanceApi {
  final ApiClient _client;
  FinanceApi({ApiClient? client}) : _client = client ?? ApiClient();

  // ---- Dashboard ------------------------------------------------------------

  Future<DashboardSummary> fetchDashboardSummary() async {
    final json = await _client.get('/api/dashboard/summary');
    return DashboardSummary.fromJson(json as Map<String, dynamic>);
  }

  // ---- Loans ------------------------------------------------------------

  Future<List<Loan>> fetchLoans() async {
    final json = await _client.get('/api/loans');
    return (json as List? ?? []).cast<Map<String, dynamic>>().map(Loan.fromJson).toList();
  }

  Future<Loan> markEmiPaid(String loanId, {double? amount, String? note}) async {
    final json = await _client.post('/api/loans/$loanId/mark-paid', body: {
      if (amount != null) 'amount': amount,
      if (note != null) 'note': note,
    });
    return Loan.fromJson(json as Map<String, dynamic>);
  }

  Future<Loan> forecloseLoan(String loanId, {required double amountPaid, String? note}) async {
    final json = await _client.post('/api/loans/$loanId/foreclose', body: {
      'amount_paid': amountPaid,
      if (note != null) 'note': note,
    });
    return Loan.fromJson(json as Map<String, dynamic>);
  }

  Future<List<LoanPayment>> fetchLoanPayments(String loanId) async {
    final json = await _client.get('/api/loans/$loanId/payments');
    return (json as List? ?? []).cast<Map<String, dynamic>>().map(LoanPayment.fromJson).toList();
  }

  // ---- Investments ------------------------------------------------------

  Future<List<Investment>> fetchInvestments() async {
    final json = await _client.get('/api/investments');
    return (json as List? ?? []).cast<Map<String, dynamic>>().map(Investment.fromJson).toList();
  }

  Future<Investment> markInvestmentPaid(String investmentId, {double? amount, String? note}) async {
    final json = await _client.post('/api/investments/$investmentId/mark-paid', body: {
      if (amount != null) 'amount': amount,
      if (note != null) 'note': note,
    });
    return Investment.fromJson(json as Map<String, dynamic>);
  }

  Future<List<InvestmentPayment>> fetchInvestmentPayments(String investmentId) async {
    final json = await _client.get('/api/investments/$investmentId/payments');
    return (json as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(InvestmentPayment.fromJson)
        .toList();
  }

  // ---- Expenses ------------------------------------------------------------

  Future<List<ExpenseCategory>> fetchExpenseCategories() async {
    final json = await _client.get('/api/expenses/categories');
    return (json as List? ?? [])
        .cast<Map<String, dynamic>>()
        .map(ExpenseCategory.fromJson)
        .toList();
  }

  Future<List<Expense>> fetchExpenses({DateTime? from, DateTime? to}) async {
    final json = await _client.get('/api/expenses', query: {
      if (from != null) 'from': _ymd(from),
      if (to != null) 'to': _ymd(to),
    });
    return (json as List? ?? []).cast<Map<String, dynamic>>().map(Expense.fromJson).toList();
  }

  Future<Expense> createExpense({
    String? categoryId,
    required double amount,
    required DateTime expenseDate,
    required String paymentMode,
    String? note,
    String? receiptUrl,
  }) async {
    final json = await _client.post('/api/expenses', body: {
      if (categoryId != null) 'category_id': categoryId,
      'amount': amount,
      'expense_date': _ymd(expenseDate),
      'payment_mode': paymentMode,
      if (note != null) 'note': note,
      if (receiptUrl != null) 'receipt_url': receiptUrl,
    });
    return Expense.fromJson(json as Map<String, dynamic>);
  }

  Future<void> deleteExpense(String id) => _client.delete('/api/expenses/$id');

  /// Uploads a receipt photo and returns whatever fields the backend's OCR
  /// step could extract (amount, date, payment mode) for the user to review
  /// before saving. Multipart requests don't fit ApiClient's JSON-only
  /// helpers, so this builds the request directly with package:http.
  Future<ScanResult> scanReceipt(File imageFile) async {
    final uri = Uri.parse('${_client.resolvedBaseUrl}/api/expenses/scan');
    final request = http.MultipartRequest('POST', uri)
      ..files.add(await http.MultipartFile.fromPath('receipt', imageFile.path));

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(response.statusCode, response.body);
    }
    return ScanResult.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  // ---- Income ------------------------------------------------------------

  Future<void> createIncomeEntry({
    required String sourceId,
    required double amount,
    required DateTime entryDate,
    String status = 'received',
    String? note,
  }) {
    return _client.post('/api/income/entries', body: {
      'source_id': sourceId,
      'amount': amount,
      'entry_date': _ymd(entryDate),
      'status': status,
      if (note != null) 'note': note,
    });
  }

  String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
