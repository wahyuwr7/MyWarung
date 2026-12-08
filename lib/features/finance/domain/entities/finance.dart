import 'package:equatable/equatable.dart';

import '../../../../core/utils/date_range.dart';
import '../../../sales/domain/entities/payment_method.dart';
import 'cash_enums.dart';

/// One movement of money in the cash book.
class CashEntry extends Equatable {
  const CashEntry({
    required this.id,
    required this.date,
    required this.account,
    required this.direction,
    required this.category,
    required this.amount,
    this.note = '',
    this.saleId,
    this.customerId,
    this.receiptNo,
    this.customerName,
  });

  final String id;
  final DateTime date;
  final CashAccount account;
  final CashDirection direction;
  final CashCategory category;

  /// Always positive.
  final int amount;
  final String note;
  final String? saleId;
  final String? customerId;

  /// Filled for display when the entry belongs to a sale.
  final String? receiptNo;

  /// Filled for display when the entry is a kasbon payment.
  final String? customerName;

  /// Positive for money in, negative for money out.
  int get signedAmount => direction == CashDirection.inflow ? amount : -amount;

  /// Entries made by checkout or kasbon screens are changed there, not in
  /// the cash book.
  bool get isManual => saleId == null && customerId == null;

  @override
  List<Object?> get props => [
        id,
        date,
        account,
        direction,
        category,
        amount,
        note,
        saleId,
        customerId,
        receiptNo,
        customerName,
      ];
}

/// Input for a cash book entry added by hand.
class NewCashEntry extends Equatable {
  const NewCashEntry({
    required this.date,
    required this.account,
    required this.direction,
    required this.category,
    required this.amount,
    this.note = '',
  });

  final DateTime date;
  final CashAccount account;
  final CashDirection direction;
  final CashCategory category;
  final int amount;
  final String note;

  @override
  List<Object?> get props => [date, account, direction, category, amount, note];
}

/// A cash book row with the balance after it.
class CashBookLine extends Equatable {
  const CashBookLine(this.entry, this.balanceAfter);

  final CashEntry entry;
  final int balanceAfter;

  @override
  List<Object?> get props => [entry, balanceAfter];
}

/// The cash book for a period, for one account or all accounts.
class CashBook extends Equatable {
  const CashBook({
    required this.range,
    required this.account,
    required this.openingBalance,
    required this.lines,
  });

  final DateRange range;

  /// Null means both accounts together.
  final CashAccount? account;
  final int openingBalance;

  /// Oldest first, so the running balance reads top to bottom.
  final List<CashBookLine> lines;

  int get totalIn => lines
      .where((l) => l.entry.direction == CashDirection.inflow)
      .fold(0, (sum, l) => sum + l.entry.amount);
  int get totalOut => lines
      .where((l) => l.entry.direction == CashDirection.outflow)
      .fold(0, (sum, l) => sum + l.entry.amount);
  int get closingBalance => openingBalance + totalIn - totalOut;

  @override
  List<Object?> get props => [range, account, openingBalance, lines];
}

/// Laba Rugi (profit and loss) for a period.
class ProfitLossReport extends Equatable {
  const ProfitLossReport({
    required this.range,
    required this.salesCount,
    required this.revenue,
    required this.revenueByMethod,
    required this.costOfGoodsSold,
    required this.expenses,
    required this.otherIncome,
  });

  final DateRange range;
  final int salesCount;

  /// Penjualan: all sales including kasbon (counted when sold).
  final int revenue;
  final Map<PaymentMethod, int> revenueByMethod;

  /// HPP: what the sold goods cost.
  final int costOfGoodsSold;

  /// Beban operasional per category.
  final Map<CashCategory, int> expenses;
  final int otherIncome;

  int get grossProfit => revenue - costOfGoodsSold;
  int get totalExpenses => expenses.values.fold(0, (sum, v) => sum + v);
  int get netProfit => grossProfit - totalExpenses + otherIncome;

  @override
  List<Object?> get props => [
        range,
        salesCount,
        revenue,
        revenueByMethod,
        costOfGoodsSold,
        expenses,
        otherIncome,
      ];
}

/// Numbers for the finance home screen.
class FinanceSummary extends Equatable {
  const FinanceSummary({
    required this.today,
    required this.month,
    required this.balances,
    required this.kasbonOutstanding,
  });

  final ProfitLossReport today;
  final ProfitLossReport month;
  final Map<CashAccount, int> balances;

  /// Total all customers still owe.
  final int kasbonOutstanding;

  int get totalBalance => balances.values.fold(0, (sum, v) => sum + v);

  @override
  List<Object?> get props => [today, month, balances, kasbonOutstanding];
}
