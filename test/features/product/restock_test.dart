import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/core/error/failure.dart';
import 'package:my_warung/core/utils/date_range.dart';
import 'package:my_warung/features/finance/data/repositories/finance_repository_impl.dart';
import 'package:my_warung/features/finance/domain/entities/cash_enums.dart';
import 'package:my_warung/features/product/data/repositories/product_repository_impl.dart';
import 'package:my_warung/features/product/data/repositories/restock_repository_impl.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/product/domain/entities/restock.dart';
import 'package:my_warung/features/product/domain/usecases/restock_usecases.dart';

void main() {
  late AppDatabase db;
  late RestockRepositoryImpl restocks;
  late RestockProductUseCase restock;
  late ProductRepositoryImpl products;
  late FinanceRepositoryImpl finance;
  final at = DateTime(2026, 12, 8, 10);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    restocks = RestockRepositoryImpl(db);
    restock = RestockProductUseCase(restocks, clock: () => at);
    products = ProductRepositoryImpl(db);
    finance = FinanceRepositoryImpl(db);
    await products.addProduct(const Product(
        id: 'p1',
        name: 'Indomie',
        barcode: '111',
        price: 3500,
        costPrice: 3000,
        stock: 10));
  });

  tearDown(() => db.close());

  Future<Product> product() async =>
      (await products.getProductByBarcode('111')).getOrElse((f) => throw f);

  group('averageCost', () {
    test('mixes old and new units by quantity', () {
      // 10 at 3.000 + 20 at 3.300 = 96.000 / 30 = 3.200
      expect(
          averageCost(stock: 10, cost: 3000, quantity: 20, unitCost: 3300),
          3200);
    });

    test('uses the new price when nothing is left', () {
      expect(averageCost(stock: 0, cost: 3000, quantity: 5, unitCost: 3400),
          3400);
    });

    test('rounds to whole rupiah', () {
      // (1 * 1000 + 2 * 1001) / 3 = 1000.67
      expect(averageCost(stock: 1, cost: 1000, quantity: 2, unitCost: 1001),
          1001);
    });
  });

  test('adds stock, averages the cost and pays from the cash drawer',
      () async {
    final result = await restock(const NewRestock(
        productId: 'p1',
        quantity: 20,
        unitCost: 3300,
        account: CashAccount.cash,
        note: 'Toko Grosir Jaya'));
    final saved = result.getOrElse((f) => throw f);

    expect(saved.stockBefore, 10);
    expect(saved.stockAfter, 30);
    expect(saved.totalCost, 66000);
    expect(saved.costBefore, 3000);
    expect(saved.costAfter, 3200);

    final p = await product();
    expect(p.stock, 30);
    expect(p.costPrice, 3200);

    final book = (await finance.getCashBook(DateRange.day(at)))
        .getOrElse((f) => throw f);
    final entry = book.lines.single.entry;
    expect(entry.category, CashCategory.stockPurchase);
    expect(entry.direction, CashDirection.outflow);
    expect(entry.amount, 66000);
    expect(entry.account, CashAccount.cash);

    // Buying stock is not an expense: Laba Rugi is untouched.
    final pl = (await finance.getProfitLoss(DateRange.day(at)))
        .getOrElse((f) => throw f);
    expect(pl.expenses, isEmpty);

    final history = (await restocks.getRestocks(DateRange.day(at)))
        .getOrElse((f) => throw f);
    expect(history.single.note, 'Toko Grosir Jaya');
  });

  test('"not recorded" leaves the cash book alone', () async {
    await restock(
        const NewRestock(productId: 'p1', quantity: 5, unitCost: 3000));
    final book = (await finance.getCashBook(DateRange.day(at)))
        .getOrElse((f) => throw f);
    expect(book.lines, isEmpty);
    expect((await product()).stock, 15);
  });

  test('rejects zero quantity and unknown products', () async {
    final zero = await restock(
        const NewRestock(productId: 'p1', quantity: 0, unitCost: 3000));
    expect(zero.getLeft().toNullable(), isA<ValidationFailure>());

    final missing = await restock(
        const NewRestock(productId: 'nope', quantity: 1, unitCost: 3000));
    expect(missing.getLeft().toNullable(), isA<NotFoundFailure>());
  });

  test('history survives deleting the product', () async {
    await restock(const NewRestock(
        productId: 'p1',
        quantity: 5,
        unitCost: 3000,
        account: CashAccount.qris));
    await products.deleteProduct('p1');
    final history = (await restocks.getRestocks(DateRange.day(at)))
        .getOrElse((f) => throw f);
    expect(history.single.productId, isNull);
    expect(history.single.productName, 'Indomie');
  });
}
