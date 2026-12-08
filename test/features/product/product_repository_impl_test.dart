import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/core/error/failure.dart';
import 'package:my_warung/features/product/data/repositories/product_repository_impl.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';

void main() {
  late AppDatabase db;
  late ProductRepositoryImpl repo;

  const indomie = Product(
      id: 'p1', name: 'Indomie', barcode: '111', price: 3500, stock: 24);
  const aqua =
      Product(id: 'p2', name: 'aqua 600ml', barcode: '222', price: 4000);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = ProductRepositoryImpl(db);
  });

  tearDown(() => db.close());

  test('add then list returns products sorted by name, case-insensitive',
      () async {
    await repo.addProduct(indomie);
    await repo.addProduct(aqua);

    final products = (await repo.getProducts()).getOrElse((_) => []);

    expect(products, [aqua, indomie]);
  });

  test('finds a product by barcode', () async {
    await repo.addProduct(indomie);

    final result = await repo.getProductByBarcode('111');

    expect(result.getRight().toNullable(), indomie);
  });

  test('unknown barcode returns NotFoundFailure', () async {
    final result = await repo.getProductByBarcode('999');

    expect(result.getLeft().toNullable(), isA<NotFoundFailure>());
  });

  test('duplicate barcode returns DuplicateFailure', () async {
    await repo.addProduct(indomie);

    final result = await repo.addProduct(
        const Product(id: 'p9', name: 'Copy', barcode: '111', price: 1));

    expect(result.getLeft().toNullable(), isA<DuplicateFailure>());
  });

  test('update changes fields and keeps stock', () async {
    await repo.addProduct(indomie);

    await repo.updateProduct(indomie.copyWith(name: 'Indomie Goreng'));
    final saved =
        (await repo.getProductByBarcode('111')).getRight().toNullable();

    expect(saved?.name, 'Indomie Goreng');
    expect(saved?.stock, 24);
  });

  test('updating a missing product returns NotFoundFailure', () async {
    final result = await repo.updateProduct(indomie);

    expect(result.getLeft().toNullable(), isA<NotFoundFailure>());
  });

  test('delete removes the product', () async {
    await repo.addProduct(indomie);

    await repo.deleteProduct('p1');

    expect((await repo.getProducts()).getRight().toNullable(), isEmpty);
  });
}
