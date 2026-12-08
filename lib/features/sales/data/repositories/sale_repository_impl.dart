import 'package:drift/drift.dart';
import 'package:fpdart/fpdart.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/utils/date_range.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../../domain/entities/payment_method.dart';
import '../../domain/entities/sale.dart';
import '../../domain/repositories/sale_repository.dart';

class SaleRepositoryImpl implements SaleRepository {
  SaleRepositoryImpl(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  @override
  Future<Either<Failure, Sale>> createSale({
    required NewSale sale,
    required int amountPaid,
    required int change,
    required DateTime at,
  }) async {
    try {
      final id = await _db.transaction(() async {
        final id = _uuid.v4();
        final receiptNo = await _nextReceiptNo(at);

        await _db.into(_db.sales).insert(SalesCompanion.insert(
              id: id,
              receiptNo: receiptNo,
              createdAt: at,
              total: sale.total,
              totalCost: sale.totalCost,
              paymentMethod: sale.paymentMethod,
              amountPaid: amountPaid,
              change: Value(change),
              customerId: Value(sale.customerId),
              note: Value(sale.note),
            ));

        for (final line in sale.lines) {
          await _db.into(_db.saleItems).insert(SaleItemsCompanion.insert(
                saleId: id,
                productId: Value(line.productId),
                productName: line.productName,
                unitPrice: line.unitPrice,
                unitCost: line.unitCost,
                quantity: line.quantity,
              ));
          if (line.productId != null) {
            final changed = await _db.customUpdate(
              'UPDATE products SET stock = stock - ?, updated_at = ? '
              'WHERE id = ? AND stock >= ?',
              variables: [
                Variable.withInt(line.quantity),
                Variable(at),
                Variable.withString(line.productId!),
                Variable.withInt(line.quantity),
              ],
              updates: {_db.products},
            );
            if (changed == 0) {
              final product = await (_db.select(_db.products)
                    ..where((p) => p.id.equals(line.productId!)))
                  .getSingleOrNull();
              // A deleted product has nothing to take stock from.
              if (product != null) {
                throw _OutOfStock(line.productName, product.stock);
              }
            }
          }
        }

        // Kasbon brings in no money now; it shows in the cash book when paid.
        final account = switch (sale.paymentMethod) {
          PaymentMethod.cash => CashAccount.cash,
          PaymentMethod.qris => CashAccount.qris,
          PaymentMethod.kasbon => null,
        };
        if (account != null && sale.total > 0) {
          await _db.into(_db.cashEntries).insert(CashEntriesCompanion.insert(
                id: _uuid.v4(),
                date: at,
                account: account,
                direction: CashDirection.inflow,
                category: CashCategory.sale,
                amount: sale.total,
                saleId: Value(id),
                note: Value('Penjualan $receiptNo'),
              ));
        }
        return id;
      });
      return await getSale(id);
    } on _OutOfStock catch (e) {
      return Left(ValidationFailure(e.message));
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  /// TRX-yyMMdd-NNNN, numbered from 1 each day.
  Future<String> _nextReceiptNo(DateTime at) async {
    final prefix = 'TRX-${DateFormat('yyMMdd').format(at)}-';
    final last = await (_db.select(_db.sales)
          ..where((s) => s.receiptNo.like('$prefix%'))
          ..orderBy([(s) => OrderingTerm.desc(s.receiptNo)])
          ..limit(1))
        .getSingleOrNull();
    final lastNumber =
        last == null ? 0 : int.parse(last.receiptNo.substring(prefix.length));
    return '$prefix${(lastNumber + 1).toString().padLeft(4, '0')}';
  }

  @override
  Future<Either<Failure, List<Sale>>> getSales(DateRange range,
      {PaymentMethod? method}) async {
    try {
      final query = _db.select(_db.sales).join([
        leftOuterJoin(
            _db.customers, _db.customers.id.equalsExp(_db.sales.customerId)),
      ])
        ..where(_db.sales.createdAt.isBiggerOrEqualValue(range.start) &
            _db.sales.createdAt.isSmallerThanValue(range.end))
        ..orderBy([OrderingTerm.desc(_db.sales.createdAt)]);
      if (method != null) {
        query.where(_db.sales.paymentMethod.equalsValue(method));
      }
      final rows = await query.get();
      return Right(rows
          .map((r) => _toSale(r.readTable(_db.sales),
              r.readTableOrNull(_db.customers)?.name, const []))
          .toList());
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, Sale>> getSale(String id) async {
    try {
      final row = await (_db.select(_db.sales).join([
        leftOuterJoin(
            _db.customers, _db.customers.id.equalsExp(_db.sales.customerId)),
      ])
            ..where(_db.sales.id.equals(id)))
          .getSingleOrNull();
      if (row == null) return Left(NotFoundFailure('Sale not found: $id'));

      final items = await (_db.select(_db.saleItems)
            ..where((i) => i.saleId.equals(id))
            ..orderBy([(i) => OrderingTerm.asc(i.id)]))
          .get();
      final lines = items
          .map((i) => SaleLine(
                productId: i.productId,
                productName: i.productName,
                unitPrice: i.unitPrice,
                unitCost: i.unitCost,
                quantity: i.quantity,
              ))
          .toList();
      return Right(_toSale(row.readTable(_db.sales),
          row.readTableOrNull(_db.customers)?.name, lines));
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  Sale _toSale(SaleRow s, String? customerName, List<SaleLine> lines) => Sale(
        id: s.id,
        receiptNo: s.receiptNo,
        createdAt: s.createdAt,
        total: s.total,
        totalCost: s.totalCost,
        paymentMethod: s.paymentMethod,
        amountPaid: s.amountPaid,
        change: s.change,
        customerId: s.customerId,
        customerName: customerName,
        note: s.note,
        lines: lines,
      );
}

/// Thrown inside the sale transaction to roll it back.
class _OutOfStock implements Exception {
  _OutOfStock(this.productName, this.stock);
  final String productName;
  final int stock;

  String get message => stock <= 0
      ? 'Stok $productName habis'
      : 'Stok $productName tinggal $stock';
}
