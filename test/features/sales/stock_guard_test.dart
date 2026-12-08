import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/core/error/failure.dart';
import 'package:my_warung/features/product/data/repositories/product_repository_impl.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/sales/domain/usecases/sale_usecases.dart';

/// Checkout refuses to sell more than is on the shelf, even if the cart was
/// filled before someone else sold the last units.
void main() {
  late AppDatabase db;
  late ProductRepositoryImpl products;
  late CompleteSaleUseCase completeSale;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    products = ProductRepositoryImpl(db);
    completeSale = CompleteSaleUseCase(SaleRepositoryImpl(db));
    await products.addProduct(const Product(
        id: 'p1', name: 'Indomie', barcode: '1', price: 3500, stock: 2));
    await products.addProduct(const Product(
        id: 'p2', name: 'Kopi', barcode: '2', price: 2000, stock: 5));
  });

  tearDown(() => db.close());

  NewSale cart(int indomie) => NewSale(
        lines: [
          const SaleLine(
              productId: 'p2',
              productName: 'Kopi',
              unitPrice: 2000,
              unitCost: 0,
              quantity: 1),
          SaleLine(
              productId: 'p1',
              productName: 'Indomie',
              unitPrice: 3500,
              unitCost: 0,
              quantity: indomie),
        ],
        paymentMethod: PaymentMethod.qris,
      );

  Future<int> stock(String barcode) async =>
      (await products.getProductByBarcode(barcode))
          .getOrElse((f) => throw f)
          .stock;

  test('selling exactly the stock leaves zero', () async {
    final result = await completeSale(cart(2));
    expect(result.isRight(), isTrue);
    expect(await stock('1'), 0);
  });

  test('overselling is refused and nothing is saved', () async {
    final result = await completeSale(cart(3));
    final failure = result.getLeft().toNullable();
    expect(failure, isA<ValidationFailure>());
    expect(failure!.message, 'Stok Indomie tinggal 2');

    // The whole sale rolled back, including the line that had stock.
    expect(await stock('1'), 2);
    expect(await stock('2'), 5);
    expect(await db.select(db.sales).get(), isEmpty);
    expect(await db.select(db.cashEntries).get(), isEmpty);
  });
}
