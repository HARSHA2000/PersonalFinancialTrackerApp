import 'package:flutter/material.dart';

double _num(dynamic v) => v == null ? 0 : (v as num).toDouble();
double? _numOrNull(dynamic v) => v == null ? null : (v as num).toDouble();
DateTime _date(dynamic v) => DateTime.parse(v as String);
DateTime? _dateOrNull(dynamic v) => v == null ? null : DateTime.parse(v as String);

enum LoanStatus { active, forecloseImminent, cleared }

LoanStatus _loanStatusFrom(String s) {
  switch (s) {
    case 'foreclose_imminent':
      return LoanStatus.forecloseImminent;
    case 'cleared':
      return LoanStatus.cleared;
    default:
      return LoanStatus.active;
  }
}

/// Maps a lender name to a representative icon purely for display —
/// the backend has no notion of icons.
IconData iconForLender(String lender) {
  final lower = lender.toLowerCase();
  if (lower.contains('card')) return Icons.credit_card_rounded;
  if (lower.contains('bike') || lower.contains('vehicle')) {
    return Icons.two_wheeler_rounded;
  }
  return Icons.account_balance_rounded;
}

class Loan {
  final String id;
  final String lender;
  final double principal;
  final double outstanding;
  final double emiAmount;
  final int emisRemaining;
  final double? interestRate;
  final double? forecloseAmount;
  final LoanStatus status;
  final DateTime startDate;
  final DateTime? nextDueDate;

  const Loan({
    required this.id,
    required this.lender,
    required this.principal,
    required this.outstanding,
    required this.emiAmount,
    required this.emisRemaining,
    this.interestRate,
    this.forecloseAmount,
    required this.status,
    required this.startDate,
    this.nextDueDate,
  });

  double get paidAmount => principal - outstanding;
  double get progress => principal == 0 ? 0 : (paidAmount / principal).clamp(0, 1);
  IconData get icon => iconForLender(lender);

  factory Loan.fromJson(Map<String, dynamic> json) => Loan(
        id: json['id'] as String,
        lender: json['lender'] as String,
        principal: _num(json['principal']),
        outstanding: _num(json['outstanding']),
        emiAmount: _num(json['emi_amount']),
        emisRemaining: json['emis_remaining'] as int,
        interestRate: _numOrNull(json['interest_rate']),
        forecloseAmount: _numOrNull(json['foreclose_amount']),
        status: _loanStatusFrom(json['status'] as String),
        startDate: _date(json['start_date']),
        nextDueDate: _dateOrNull(json['next_due_date']),
      );
}

class LoanPayment {
  final String id;
  final String loanId;
  final double amount;
  final DateTime paymentDate;
  final String type; // "emi" | "foreclose"
  final String? note;

  const LoanPayment({
    required this.id,
    required this.loanId,
    required this.amount,
    required this.paymentDate,
    required this.type,
    this.note,
  });

  factory LoanPayment.fromJson(Map<String, dynamic> json) => LoanPayment(
        id: json['id'] as String,
        loanId: json['loan_id'] as String,
        amount: _num(json['amount']),
        paymentDate: _date(json['payment_date']),
        type: json['type'] as String,
        note: json['note'] as String?,
      );
}

enum InvestmentType { sip, pli, rd, other }

InvestmentType _investmentTypeFrom(String s) {
  switch (s) {
    case 'sip':
      return InvestmentType.sip;
    case 'pli':
      return InvestmentType.pli;
    case 'rd':
      return InvestmentType.rd;
    default:
      return InvestmentType.other;
  }
}

class Investment {
  final String id;
  final String name;
  final InvestmentType type;
  final double monthlyAmount;
  final int? dayOfMonth;
  final DateTime startDate;
  final double totalInvested;
  final double? currentValue;
  final String status;

  const Investment({
    required this.id,
    required this.name,
    required this.type,
    required this.monthlyAmount,
    this.dayOfMonth,
    required this.startDate,
    required this.totalInvested,
    this.currentValue,
    required this.status,
  });

  String get typeLabel {
    switch (type) {
      case InvestmentType.sip:
        return 'Mutual fund';
      case InvestmentType.pli:
        return 'Insurance-cum-savings';
      case InvestmentType.rd:
        return 'Bank RD';
      case InvestmentType.other:
        return 'Savings plan';
    }
  }

  factory Investment.fromJson(Map<String, dynamic> json) => Investment(
        id: json['id'] as String,
        name: json['name'] as String,
        type: _investmentTypeFrom(json['type'] as String),
        monthlyAmount: _num(json['monthly_amount']),
        dayOfMonth: json['day_of_month'] as int?,
        startDate: _date(json['start_date']),
        totalInvested: _num(json['total_invested']),
        currentValue: _numOrNull(json['current_value']),
        status: json['status'] as String,
      );
}

class InvestmentPayment {
  final String id;
  final String investmentId;
  final double amount;
  final DateTime paymentDate;
  final String? note;

  const InvestmentPayment({
    required this.id,
    required this.investmentId,
    required this.amount,
    required this.paymentDate,
    this.note,
  });

  factory InvestmentPayment.fromJson(Map<String, dynamic> json) => InvestmentPayment(
        id: json['id'] as String,
        investmentId: json['investment_id'] as String,
        amount: _num(json['amount']),
        paymentDate: _date(json['payment_date']),
        note: json['note'] as String?,
      );
}

class ExpenseCategory {
  final String id;
  final String name;
  const ExpenseCategory({required this.id, required this.name});

  factory ExpenseCategory.fromJson(Map<String, dynamic> json) => ExpenseCategory(
        id: json['id'] as String,
        name: json['name'] as String,
      );
}

class Expense {
  final String id;
  final String? categoryId;
  final String? categoryName;
  final double amount;
  final DateTime expenseDate;
  final String paymentMode;
  final String? note;
  final String? receiptUrl;

  const Expense({
    required this.id,
    this.categoryId,
    this.categoryName,
    required this.amount,
    required this.expenseDate,
    required this.paymentMode,
    this.note,
    this.receiptUrl,
  });

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        categoryId: json['category_id'] as String?,
        categoryName: json['category_name'] as String?,
        amount: _num(json['amount']),
        expenseDate: _date(json['expense_date']),
        paymentMode: json['payment_mode'] as String,
        note: json['note'] as String?,
        receiptUrl: json['receipt_url'] as String?,
      );
}

class DashboardSummary {
  final double totalIncome;
  final double totalExpenses;
  final double totalEmiPaid;
  final double totalEmiDue;
  final double totalInvestmentPaid;
  final double netSavings;
  final double totalOutstandingDebt;
  final double totalPaidOffDebt;
  final int emisPaidCount;
  final int emisTotalCount;

  const DashboardSummary({
    required this.totalIncome,
    required this.totalExpenses,
    required this.totalEmiPaid,
    required this.totalEmiDue,
    required this.totalInvestmentPaid,
    required this.netSavings,
    required this.totalOutstandingDebt,
    required this.totalPaidOffDebt,
    required this.emisPaidCount,
    required this.emisTotalCount,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) => DashboardSummary(
        totalIncome: _num(json['total_income']),
        totalExpenses: _num(json['total_expenses']),
        totalEmiPaid: _num(json['total_emi_paid']),
        totalEmiDue: _num(json['total_emi_due']),
        totalInvestmentPaid: _num(json['total_investment_paid']),
        netSavings: _num(json['net_savings']),
        totalOutstandingDebt: _num(json['total_outstanding_debt']),
        totalPaidOffDebt: _num(json['total_paid_off_debt']),
        emisPaidCount: json['emis_paid_count'] as int,
        emisTotalCount: json['emis_total_count'] as int,
      );
}

class ScanResult {
  final double? amount;
  final DateTime? date;
  final String? paymentMode;

  const ScanResult({this.amount, this.date, this.paymentMode});

  factory ScanResult.fromJson(Map<String, dynamic> json) => ScanResult(
        amount: _numOrNull(json['amount']),
        date: _dateOrNull(json['date']),
        paymentMode: json['payment_mode'] as String?,
      );
}
