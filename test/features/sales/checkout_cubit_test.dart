import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/features/billing/domain/entities/cart_item.dart';
import 'package:my_warung/features/customer/domain/entities/customer.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/sales/data/repositories/sale_repository_impl.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/usecases/sale_usecases.dart';
import 'package:my_warung/features/sales/presentation/cubit/checkout_cubit.dart';
import 'package:my_warung/features/settings/domain/repositories/printer_repository.dart';
import 'package:my_warung/features/shop/domain/entities/shop.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';

class FakePrinter implements PrinterRepository {
  Sale? printed;
  String? error;

  @override
  Future<String?> printSale(Shop shop, Sale sale) async {
    printed = sale;
    return error;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late FakePrinter printer;
  late CheckoutCubit cubit;

  const indomie = Product(
      id: 'p1', name: 'Indomie', barcode: '1', price: 3500, costPrice: 3000);
  const cart = [CartItem(product: indomie, quantity: 2)];

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await db.into(db.products).insert(ProductsCompanion.insert(
        id: 'p1',
        name: 'Indomie',
        barcode: '1',
        price: 3500,
        stock: const Value(10)));
    printer = FakePrinter();
    cubit = CheckoutCubit(
      completeSale: CompleteSaleUseCase(SaleRepositoryImpl(db)),
      printerRepository: printer,
    );
  });

  tearDown(() async {
    await cubit.close();
    await db.close();
  });

  test('starts on cash and needs enough money', () {
    expect(cubit.state.method, PaymentMethod.cash);
    expect(cubit.state.canSubmit(7000), isFalse);
    cubit.setAmountPaid(7000);
    expect(cubit.state.canSubmit(7000), isTrue);
  });

  test('kasbon needs a customer', () {
    cubit.selectMethod(PaymentMethod.kasbon);
    expect(cubit.state.canSubmit(7000), isFalse);
    cubit.selectCustomer(const CustomerBalance(
        customer: Customer(id: 'c1', name: 'Budi'),
        totalKasbon: 0,
        totalPaid: 0));
    expect(cubit.state.canSubmit(7000), isTrue);
  });

  test('submit saves the sale with the cart cost price', () async {
    cubit.setAmountPaid(10000);
    await cubit.submit(cart);

    expect(cubit.state.status, CheckoutStatus.completed);
    final sale = cubit.state.sale!;
    expect(sale.total, 7000);
    expect(sale.totalCost, 6000);
    expect(sale.change, 3000);
    expect(sale.receiptNo, startsWith('TRX-'));
  });

  test('a refused sale returns to editing with an error message', () async {
    cubit.setAmountPaid(1000);
    await cubit.submit(cart);

    expect(cubit.state.status, CheckoutStatus.editing);
    expect(cubit.state.messageIsError, isTrue);
    expect(cubit.state.message, 'Uang yang dibayar kurang');
  });

  test('printing reports success or the printer error', () async {
    cubit.selectMethod(PaymentMethod.qris);
    await cubit.submit(cart);

    await cubit.printReceipt(const Shop(name: 'Warung'));
    expect(printer.printed?.id, cubit.state.sale!.id);
    expect(cubit.state.message, 'Struk dicetak');

    printer.error = 'Printer belum diatur';
    await cubit.printReceipt(const Shop(name: 'Warung'));
    expect(cubit.state.message, 'Printer belum diatur');
    expect(cubit.state.messageIsError, isTrue);
  });
}
