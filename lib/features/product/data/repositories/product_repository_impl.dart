import 'package:drift/drift.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/error/failure.dart';
import '../../domain/entities/product.dart';
import '../../domain/repositories/product_repository.dart';

class ProductRepositoryImpl implements ProductRepository {
  ProductRepositoryImpl(this._db);

  final AppDatabase _db;

  @override
  Future<Either<Failure, List<Product>>> getProducts() => _guard(() async {
        final rows = await (_db.select(_db.products)
              ..orderBy([(p) => OrderingTerm.asc(p.name.lower())]))
            .get();
        return rows.map(_toEntity).toList();
      });

  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async {
    final result = await _guard(() => (_db.select(_db.products)
          ..where((p) => p.barcode.equals(barcode)))
        .getSingleOrNull());
    return result.flatMap((row) => row == null
        ? Left(NotFoundFailure('Product not found: $barcode'))
        : Right(_toEntity(row)));
  }

  @override
  Future<Either<Failure, void>> addProduct(Product product) =>
      _guard(() => _db.into(_db.products).insert(ProductsCompanion.insert(
            id: product.id,
            name: product.name,
            barcode: product.barcode,
            price: product.price,
            costPrice: Value(product.costPrice),
            stock: Value(product.stock),
          )));

  @override
  Future<Either<Failure, void>> updateProduct(Product product) async {
    final result = await _guard(() => (_db.update(_db.products)
              ..where((p) => p.id.equals(product.id)))
            .write(ProductsCompanion(
          name: Value(product.name),
          barcode: Value(product.barcode),
          price: Value(product.price),
          costPrice: Value(product.costPrice),
          stock: Value(product.stock),
          updatedAt: Value(DateTime.now()),
        )));
    return result.flatMap((changed) => changed == 0
        ? Left(NotFoundFailure('Product not found: ${product.id}'))
        : const Right(null));
  }

  @override
  Future<Either<Failure, void>> deleteProduct(String id) => _guard(
      () => (_db.delete(_db.products)..where((p) => p.id.equals(id))).go());

  Product _toEntity(ProductRow row) => Product(
        id: row.id,
        name: row.name,
        barcode: row.barcode,
        price: row.price,
        costPrice: row.costPrice,
        stock: row.stock,
      );

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() body) async {
    try {
      return Right(await body());
    } catch (e) {
      // Checked by message: on device drift runs SQLite in a background
      // isolate and wraps the original SqliteException.
      if (e.toString().contains('UNIQUE constraint failed: products.barcode')) {
        return const Left(DuplicateFailure('Barcode is already used'));
      }
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
