import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/core/error/failure.dart';
import 'package:my_warung/core/utils/date_range.dart';
import 'package:my_warung/features/customer/data/repositories/customer_repository_impl.dart';
import 'package:my_warung/features/customer/domain/usecases/customer_usecases.dart';
import 'package:my_warung/features/finance/data/repositories/finance_repository_impl.dart';
import 'package:my_warung/features/finance/domain/entities/cash_enums.dart';
import 'package:my_warung/features/finance/domain/entities/finance.dart';
import 'package:my_warung/features/finance/domain/usecases/finance_usecases.dart';
import 'package:my_warung/features/product/data/repositories/product_repository_impl.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/sales/domain/usecases/sale_usecases.dart';

/// Two days in a warung, run through the real repositories and SQLite.
///
/// Day 1 (7 Dec): owner puts in Rp500.000 capital, buys Rp200.000 of stock.
/// Day 2 (8 Dec): a cash sale, a QRIS sale, a kasbon sale, electricity,
/// a kasbon payment, other income and an owner withdrawal.
void main() {
  late AppDatabase db;
  late ProductRepositoryImpl products;
  late SaleRepositoryImpl sales;
  late CustomerRepositoryImpl customers;
  late FinanceRepositoryImpl finance;
  late DateTime now;
  late CompleteSaleUseCase completeSale;

  const indomie = Product(
      id: 'indomie',
      name: 'Indomie',
      barcode: '111',
      price: 3500,
      costPrice: 3000,
      stock: 10);
  const kopi = Product(
      id: 'kopi',
      name: 'Kopi Sachet',
      barcode: '222',
      price: 2000,
      costPrice: 1200,
      stock: 5);

  SaleLine line(Product p, int qty) => SaleLine(
      productId: p.id,
      productName: p.name,
      unitPrice: p.price,
      unitCost: p.costPrice,
      quantity: qty);

  final day1 = DateTime(2026, 12, 7);
  final day2 = DateTime(2026, 12, 8);
  DateTime at(DateTime day, int hour, [int minute = 0]) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  Future<void> addEntry(DateTime date, CashAccount account,
      CashDirection direction, CashCategory category, int amount) async {
    final result = await AddCashEntryUseCase(finance)(NewCashEntry(
        date: date,
        account: account,
        direction: direction,
        category: category,
        amount: amount));
    expect(result.isRight(), isTrue, reason: '$result');
  }

  Future<Sale> sell(DateTime time, NewSale sale) async {
    now = time;
    final result = await completeSale(sale);
    return result.getOrElse((f) => throw StateError(f.message));
  }

  late String budiId;
  late Sale cashSale;

  setUpAll(() => initializeDateFormatting('id_ID'));

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    products = ProductRepositoryImpl(db);
    sales = SaleRepositoryImpl(db);
    customers = CustomerRepositoryImpl(db);
    finance = FinanceRepositoryImpl(db);
    completeSale = CompleteSaleUseCase(sales, clock: () => now);

    await products.addProduct(indomie);
    await products.addProduct(kopi);
    budiId = (await customers.addCustomer(name: 'Budi', phone: '0812'))
        .getOrElse((f) => throw StateError(f.message))
        .id;

    // Day 1
    await addEntry(at(day1, 8), CashAccount.cash, CashDirection.inflow,
        CashCategory.capital, 500000);
    await addEntry(at(day1, 9), CashAccount.cash, CashDirection.outflow,
        CashCategory.stockPurchase, 200000);

    // Day 2
    cashSale = await sell(
        at(day2, 10),
        NewSale(
            lines: [line(indomie, 2), line(kopi, 1)],
            paymentMethod: PaymentMethod.cash,
            amountPaid: 10000));
    await sell(at(day2, 11),
        NewSale(lines: [line(kopi, 1)], paymentMethod: PaymentMethod.qris));
    await sell(
        at(day2, 12),
        NewSale(
            lines: [line(indomie, 3)],
            paymentMethod: PaymentMethod.kasbon,
            customerId: budiId));
    await addEntry(at(day2, 13), CashAccount.cash, CashDirection.outflow,
        CashCategory.utilities, 50000);
    final payment = await RecordKasbonPaymentUseCase(customers)(
        KasbonPaymentParams(
            customerId: budiId,
            amount: 5000,
            account: CashAccount.cash,
            date: at(day2, 14)));
    expect(payment.isRight(), isTrue, reason: '$payment');
    await addEntry(at(day2, 15), CashAccount.qris, CashDirection.inflow,
        CashCategory.otherIncome, 3000);
    await addEntry(at(day2, 16), CashAccount.cash, CashDirection.outflow,
        CashCategory.ownerWithdrawal, 20000);
  });

  tearDown(() => db.close());

  group('checkout', () {
    test('cash sale stores totals, change and a numbered receipt', () {
      expect(cashSale.receiptNo, 'TRX-261208-0001');
      expect(cashSale.total, 9000);
      expect(cashSale.totalCost, 7200);
      expect(cashSale.amountPaid, 10000);
      expect(cashSale.change, 1000);
      expect(cashSale.lines, hasLength(2));
    });

    test('receipt numbers count up within the day', () async {
      final day2Sales =
          (await sales.getSales(DateRange.day(day2))).getOrElse((_) => []);
      expect(day2Sales.map((s) => s.receiptNo), [
        'TRX-261208-0003',
        'TRX-261208-0002',
        'TRX-261208-0001',
      ]);
      expect(day2Sales.first.customerName, 'Budi');
    });

    test('selling reduces stock', () async {
      final list = (await products.getProducts()).getOrElse((_) => []);
      final stock = {for (final p in list) p.id: p.stock};
      expect(stock, {'indomie': 10 - 2 - 3, 'kopi': 5 - 1 - 1});
    });

    test('past sales keep their prices after the product changes or is deleted',
        () async {
      await products.updateProduct(indomie.copyWith(price: 4000));
      await products.deleteProduct('kopi');

      final sale = (await sales.getSale(cashSale.id)).getRight().toNullable()!;
      expect(sale.total, 9000);
      expect(sale.lines.map((l) => (l.productId, l.productName, l.unitPrice)),
          [('indomie', 'Indomie', 3500), (null, 'Kopi Sachet', 2000)]);
    });
  });

  group('laba rugi', () {
    test('day 2', () async {
      final report = (await finance.getProfitLoss(DateRange.day(day2)))
          .getRight()
          .toNullable()!;

      expect(report.salesCount, 3);
      expect(report.revenue, 9000 + 2000 + 10500);
      expect(report.revenueByMethod, {
        PaymentMethod.cash: 9000,
        PaymentMethod.qris: 2000,
        PaymentMethod.kasbon: 10500,
      });
      expect(report.costOfGoodsSold, 7200 + 1200 + 9000);
      expect(report.grossProfit, 21500 - 17400);
      // Kasbon payment, prive and capital are not expenses or income.
      expect(report.expenses, {CashCategory.utilities: 50000});
      expect(report.otherIncome, 3000);
      expect(report.netProfit, 4100 - 50000 + 3000);
    });

    test('day 1 has no profit: capital and stock purchases are excluded',
        () async {
      final report = (await finance.getProfitLoss(DateRange.day(day1)))
          .getRight()
          .toNullable()!;
      expect(report.revenue, 0);
      expect(report.totalExpenses, 0);
      expect(report.netProfit, 0);
    });

    test('the month adds up the days', () async {
      final report = (await finance.getProfitLoss(DateRange.month(day2)))
          .getRight()
          .toNullable()!;
      expect(report.netProfit, -42900);
    });
  });

  group('buku kas', () {
    test('cash drawer on day 2 with opening and running balance', () async {
      final book = (await finance.getCashBook(DateRange.day(day2),
              account: CashAccount.cash))
          .getRight()
          .toNullable()!;

      expect(book.openingBalance, 500000 - 200000);
      expect(
          book.lines.map(
              (l) => (l.entry.category, l.entry.signedAmount, l.balanceAfter)),
          [
            (CashCategory.sale, 9000, 309000),
            (CashCategory.utilities, -50000, 259000),
            (CashCategory.debtPayment, 5000, 264000),
            (CashCategory.ownerWithdrawal, -20000, 244000),
          ]);
      expect(book.totalIn, 14000);
      expect(book.totalOut, 70000);
      expect(book.closingBalance, 244000);
      expect(book.lines.first.entry.receiptNo, 'TRX-261208-0001');
      expect(book.lines[2].entry.customerName, 'Budi');
    });

    test('kasbon sale adds nothing to the cash book', () async {
      final book = (await finance.getCashBook(DateRange.day(day2)))
          .getRight()
          .toNullable()!;
      expect(book.lines.where((l) => l.entry.amount == 10500), isEmpty);
    });

    test('balances per account at end of day 2', () async {
      final balances = (await finance.getBalances(DateRange.day(day2).end))
          .getRight()
          .toNullable();
      expect(balances, {CashAccount.cash: 244000, CashAccount.qris: 5000});
    });

    test('only manual entries can be deleted', () async {
      final book = (await finance.getCashBook(DateRange.day(day2)))
          .getRight()
          .toNullable()!;
      final saleEntry = book.lines.first.entry;
      final manual = book.lines
          .firstWhere((l) => l.entry.category == CashCategory.utilities)
          .entry;

      expect(
          (await finance.deleteCashEntry(saleEntry.id)).getLeft().toNullable(),
          isA<ValidationFailure>());
      expect((await finance.deleteCashEntry(manual.id)).isRight(), isTrue);
    });
  });

  group('kasbon', () {
    test('customer owes the kasbon minus payments', () async {
      final budi =
          (await customers.getCustomerBalance(budiId)).getRight().toNullable()!;
      expect(budi.totalKasbon, 10500);
      expect(budi.totalPaid, 5000);
      expect(budi.outstanding, 5500);
      expect(budi.lastActivity, at(day2, 14));
    });

    test('history lists sale and payment, newest first', () async {
      final history =
          (await customers.getKasbonHistory(budiId)).getRight().toNullable()!;
      expect(history.map((h) => (h.type.name, h.amount)),
          [('payment', 5000), ('sale', 10500)]);
    });

    test('cannot pay more than what is owed', () async {
      final result = await RecordKasbonPaymentUseCase(customers)(
          KasbonPaymentParams(
              customerId: budiId,
              amount: 6000,
              account: CashAccount.cash,
              date: at(day2, 17)));
      expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    });

    test('summary shows total outstanding and today numbers', () async {
      final summary =
          (await finance.getSummary(at(day2, 18))).getRight().toNullable()!;
      expect(summary.kasbonOutstanding, 5500);
      expect(summary.today.revenue, 21500);
      expect(
          summary.balances, {CashAccount.cash: 244000, CashAccount.qris: 5000});
      expect(summary.totalBalance, 249000);
    });
  });

  group('day boundaries', () {
    test('a sale at 23:59 belongs to that day, 00:00 to the next', () async {
      final day3 = DateTime(2026, 12, 9);
      await sell(at(day2, 23, 59),
          NewSale(lines: [line(kopi, 1)], paymentMethod: PaymentMethod.qris));
      await sell(at(day3, 0, 0),
          NewSale(lines: [line(kopi, 1)], paymentMethod: PaymentMethod.qris));

      final d2 = (await finance.getProfitLoss(DateRange.day(day2)))
          .getRight()
          .toNullable()!;
      final d3 = (await finance.getProfitLoss(DateRange.day(day3)))
          .getRight()
          .toNullable()!;
      expect(d2.salesCount, 4);
      expect(d3.salesCount, 1);
      expect(
          (await sales.getSales(DateRange.day(day3)))
              .getOrElse((_) => [])
              .single
              .receiptNo,
          'TRX-261209-0001');
    });
  });
}
