import 'package:drift/drift.dart';
import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/utils/date_range.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../../domain/entities/restock.dart';
import '../../domain/repositories/restock_repository.dart';

class RestockRepositoryImpl implements RestockRepository {
  RestockRepositoryImpl(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  @override
  Future<Either<Failure, Restock>> restock(NewRestock restock,
      {required DateTime at}) async {
    try {
      final row = await _db.transaction(() async {
        final product = await (_db.select(_db.products)
              ..where((p) => p.id.equals(restock.productId)))
            .getSingleOrNull();
        if (product == null) return null;

        final costAfter = averageCost(
          stock: product.stock,
          cost: product.costPrice,
          quantity: restock.quantity,
          unitCost: restock.unitCost,
        );
        await (_db.update(_db.products)..where((p) => p.id.equals(product.id)))
            .write(ProductsCompanion(
          stock: Value(product.stock + restock.quantity),
          costPrice: Value(costAfter),
          updatedAt: Value(at),
        ));

        final row = RestockRow(
          id: _uuid.v4(),
          productId: product.id,
          productName: product.name,
          quantity: restock.quantity,
          unitCost: restock.unitCost,
          totalCost: restock.totalCost,
          stockBefore: product.stock,
          costBefore: product.costPrice,
          costAfter: costAfter,
          account: restock.account,
          note: restock.note.trim(),
          createdAt: at,
        );
        await _db.into(_db.restocks).insert(row);

        if (restock.account != null && restock.totalCost > 0) {
          await _db.into(_db.cashEntries).insert(CashEntriesCompanion.insert(
                id: _uuid.v4(),
                date: at,
                account: restock.account!,
                direction: CashDirection.outflow,
                category: CashCategory.stockPurchase,
                amount: restock.totalCost,
                note: Value('Restok ${product.name} x${restock.quantity}'),
                restockId: Value(row.id),
              ));
        }
        return row;
      });
      if (row == null) {
        return const Left(NotFoundFailure('Produk tidak ditemukan'));
      }
      return Right(_toEntity(row));
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<Restock>>> getRestocks(DateRange range) async {
    try {
      final rows = await (_db.select(_db.restocks)
            ..where((r) =>
                r.createdAt.isBiggerOrEqualValue(range.start) &
                r.createdAt.isSmallerThanValue(range.end))
            ..orderBy([(r) => OrderingTerm.desc(r.createdAt)]))
          .get();
      return Right(rows.map(_toEntity).toList());
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  Restock _toEntity(RestockRow r) => Restock(
        id: r.id,
        productId: r.productId,
        productName: r.productName,
        quantity: r.quantity,
        unitCost: r.unitCost,
        totalCost: r.totalCost,
        stockBefore: r.stockBefore,
        costBefore: r.costBefore,
        costAfter: r.costAfter,
        account: r.account,
        note: r.note,
        createdAt: r.createdAt,
      );
}
