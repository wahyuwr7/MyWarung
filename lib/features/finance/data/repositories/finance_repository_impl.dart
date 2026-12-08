import 'package:drift/drift.dart';
import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/utils/date_range.dart';
import '../../../sales/domain/entities/payment_method.dart';
import '../../domain/entities/cash_enums.dart';
import '../../domain/entities/finance.dart';
import '../../domain/repositories/finance_repository.dart';

class FinanceRepositoryImpl implements FinanceRepository {
  FinanceRepositoryImpl(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  @override
  Future<Either<Failure, CashEntry>> addCashEntry(NewCashEntry entry) =>
      _guard(() async {
        final id = _uuid.v4();
        await _db.into(_db.cashEntries).insert(CashEntriesCompanion.insert(
              id: id,
              date: entry.date,
              account: entry.account,
              direction: entry.direction,
              category: entry.category,
              amount: entry.amount,
              note: Value(entry.note),
            ));
        return CashEntry(
          id: id,
          date: entry.date,
          account: entry.account,
          direction: entry.direction,
          category: entry.category,
          amount: entry.amount,
          note: entry.note,
        );
      });

  @override
  Future<Either<Failure, void>> deleteCashEntry(String id) async {
    final result = await _guard(() => (_db.delete(_db.cashEntries)
          ..where((e) =>
              e.id.equals(id) & e.saleId.isNull() & e.customerId.isNull()))
        .go());
    return result.flatMap((deleted) => deleted == 0
        ? const Left(ValidationFailure(
            'Transaksi ini dibuat otomatis dan tidak bisa dihapus di sini'))
        : const Right(null));
  }

  @override
  Future<Either<Failure, CashBook>> getCashBook(DateRange range,
          {CashAccount? account}) =>
      _guard(() async {
        final opening = await _balanceBefore(range.start, account);

        final e = _db.cashEntries;
        final query = _db.select(e).join([
          leftOuterJoin(_db.sales, _db.sales.id.equalsExp(e.saleId)),
          leftOuterJoin(
              _db.customers, _db.customers.id.equalsExp(e.customerId)),
        ])
          ..where(e.date.isBiggerOrEqualValue(range.start) &
              e.date.isSmallerThanValue(range.end))
          ..orderBy([OrderingTerm.asc(e.date), OrderingTerm.asc(e.createdAt)]);
        if (account != null) query.where(e.account.equalsValue(account));

        var balance = opening;
        final lines = <CashBookLine>[];
        for (final row in await query.get()) {
          final entry = _toEntry(row.readTable(e),
              receiptNo: row.readTableOrNull(_db.sales)?.receiptNo,
              customerName: row.readTableOrNull(_db.customers)?.name);
          balance += entry.signedAmount;
          lines.add(CashBookLine(entry, balance));
        }
        return CashBook(
          range: range,
          account: account,
          openingBalance: opening,
          lines: lines,
        );
      });

  @override
  Future<Either<Failure, ProfitLossReport>> getProfitLoss(DateRange range) =>
      _guard(() => _profitLoss(range));

  @override
  Future<Either<Failure, Map<CashAccount, int>>> getBalances(DateTime at) =>
      _guard(() => _balances(at));

  @override
  Future<Either<Failure, FinanceSummary>> getSummary(DateTime now) =>
      _guard(() async {
        final outstanding = await _db.customSelect(
          '''
SELECT
  COALESCE((SELECT SUM(total) FROM sales WHERE payment_method = 'kasbon'), 0)
  - COALESCE((SELECT SUM(amount) FROM cash_entries
              WHERE category = 'debtPayment'), 0) AS outstanding
''',
          readsFrom: {_db.sales, _db.cashEntries},
        ).getSingle();
        return FinanceSummary(
          today: await _profitLoss(DateRange.day(now)),
          month: await _profitLoss(DateRange.month(now)),
          // Include everything recorded up to the end of today.
          balances: await _balances(DateRange.day(now).end),
          kasbonOutstanding: outstanding.read<int>('outstanding'),
        );
      });

  // ---------------------------------------------------------------------------

  Future<ProfitLossReport> _profitLoss(DateRange range) async {
    final s = _db.sales;
    final inRange = s.createdAt.isBiggerOrEqualValue(range.start) &
        s.createdAt.isSmallerThanValue(range.end);

    final count = s.id.count();
    final revenue = s.total.sum();
    final cost = s.totalCost.sum();
    final byMethod = await (_db.selectOnly(s)
          ..addColumns([s.paymentMethod, count, revenue, cost])
          ..where(inRange)
          ..groupBy([s.paymentMethod]))
        .get();

    final revenueByMethod = <PaymentMethod, int>{};
    var salesCount = 0, totalRevenue = 0, totalCost = 0;
    for (final row in byMethod) {
      final method =
          s.paymentMethod.converter.fromSql(row.read(s.paymentMethod)!);
      revenueByMethod[method] = row.read(revenue) ?? 0;
      salesCount += row.read(count) ?? 0;
      totalRevenue += row.read(revenue) ?? 0;
      totalCost += row.read(cost) ?? 0;
    }

    final e = _db.cashEntries;
    final amount = e.amount.sum();
    final byCategory = await (_db.selectOnly(e)
          ..addColumns([e.category, amount])
          ..where(e.date.isBiggerOrEqualValue(range.start) &
              e.date.isSmallerThanValue(range.end))
          ..groupBy([e.category]))
        .get();

    final expenses = <CashCategory, int>{};
    var otherIncome = 0;
    for (final row in byCategory) {
      final category = e.category.converter.fromSql(row.read(e.category)!);
      final total = row.read(amount) ?? 0;
      switch (category.reportGroup) {
        case CashReportGroup.expense:
          expenses[category] = total;
        case CashReportGroup.otherIncome:
          otherIncome += total;
        case CashReportGroup.sales || CashReportGroup.none:
          break;
      }
    }

    return ProfitLossReport(
      range: range,
      salesCount: salesCount,
      revenue: totalRevenue,
      revenueByMethod: revenueByMethod,
      costOfGoodsSold: totalCost,
      expenses: expenses,
      otherIncome: otherIncome,
    );
  }

  Future<Map<CashAccount, int>> _balances(DateTime before) async {
    return {
      for (final account in CashAccount.values)
        account: await _balanceBefore(before, account),
    };
  }

  /// Sum of everything recorded strictly before [before].
  Future<int> _balanceBefore(DateTime before, CashAccount? account) async {
    final e = _db.cashEntries;
    final signed = CaseWhenExpression<int>(
      cases: [
        CaseWhen(e.direction.equalsValue(CashDirection.inflow), then: e.amount),
      ],
      orElse: -e.amount,
    ).sum();
    final query = _db.selectOnly(e)
      ..addColumns([signed])
      ..where(e.date.isSmallerThanValue(before));
    if (account != null) query.where(e.account.equalsValue(account));
    return (await query.getSingle()).read(signed) ?? 0;
  }

  CashEntry _toEntry(CashEntryRow r,
          {String? receiptNo, String? customerName}) =>
      CashEntry(
        id: r.id,
        date: r.date,
        account: r.account,
        direction: r.direction,
        category: r.category,
        amount: r.amount,
        note: r.note,
        saleId: r.saleId,
        customerId: r.customerId,
        receiptNo: receiptNo,
        customerName: customerName,
      );

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() body) async {
    try {
      return Right(await body());
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
