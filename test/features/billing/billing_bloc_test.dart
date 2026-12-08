import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:my_warung/core/error/failure.dart';
import 'package:my_warung/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/product/domain/repositories/product_repository.dart';
import 'package:my_warung/features/product/domain/usecases/product_usecases.dart';
import 'package:my_warung/features/settings/domain/repositories/printer_repository.dart';

class FakeProductRepository implements ProductRepository {
  FakeProductRepository(this.products);
  final List<Product> products;

  @override
  Future<Either<Failure, Product>> getProductByBarcode(String barcode) async {
    final match = products.where((p) => p.barcode == barcode);
    return match.isEmpty
        ? const Left(NotFoundFailure('Product not found'))
        : Right(match.first);
  }

  @override
  Future<Either<Failure, List<Product>>> getProducts() async => Right(products);

  @override
  Future<Either<Failure, void>> addProduct(Product product) async =>
      const Right(null);

  @override
  Future<Either<Failure, void>> updateProduct(Product product) async =>
      const Right(null);

  @override
  Future<Either<Failure, void>> deleteProduct(String id) async =>
      const Right(null);
}

/// Billing tests don't print; any printer call fails the test.
class FakePrinterRepository implements PrinterRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('Unexpected printer call: ${invocation.memberName}');
}

const indomie =
    Product(id: 'p1', name: 'Indomie', barcode: '111', price: 3500, stock: 10);
const teh =
    Product(id: 'p2', name: 'Teh Botol', barcode: '222', price: 5000, stock: 5);

/// Lets queued events (including ones the bloc adds itself) finish.
Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late BillingBloc bloc;

  setUp(() {
    bloc = BillingBloc(
      getProductByBarcodeUseCase:
          GetProductByBarcodeUseCase(FakeProductRepository([indomie, teh])),
      printerRepository: FakePrinterRepository(),
    );
  });

  tearDown(() => bloc.close());

  test('scanning a known barcode adds it to the cart', () async {
    bloc.add(const ScanBarcodeEvent('111'));
    await settle();

    expect(bloc.state.cartItems.single.product, indomie);
    expect(bloc.state.cartItems.single.quantity, 1);
  });

  test('adding the same product twice increases quantity', () async {
    bloc
      ..add(const AddProductToCartEvent(indomie))
      ..add(const AddProductToCartEvent(indomie));
    await settle();

    expect(bloc.state.cartItems.single.quantity, 2);
    expect(bloc.state.totalAmount, 7000);
  });

  test('total sums all items', () async {
    bloc
      ..add(const AddProductToCartEvent(indomie))
      ..add(const AddProductToCartEvent(teh))
      ..add(const UpdateQuantityEvent('p2', 3));
    await settle();

    expect(bloc.state.totalAmount, 3500 + 5000 * 3);
  });

  test('setting quantity to 0 removes the item', () async {
    bloc
      ..add(const AddProductToCartEvent(indomie))
      ..add(const UpdateQuantityEvent('p1', 0));
    await settle();

    expect(bloc.state.cartItems, isEmpty);
  });

  test('an unknown barcode reports an error every time it is scanned',
      () async {
    final errors = <String>[];
    final sub = bloc.stream
        .where((s) => s.error != null)
        .listen((s) => errors.add(s.error!));

    bloc.add(const ScanBarcodeEvent('999'));
    await settle();
    bloc.add(const ScanBarcodeEvent('999'));
    await settle();
    await sub.cancel();

    expect(errors, ['Product not found: 999', 'Product not found: 999']);
    expect(bloc.state.error, isNull);
    expect(bloc.state.cartItems, isEmpty);
  });

  test('clear cart empties everything', () async {
    bloc.add(const AddProductToCartEvent(indomie));
    await settle();
    bloc.add(ClearCartEvent());
    await settle();

    expect(bloc.state.cartItems, isEmpty);
    expect(bloc.state.totalAmount, 0);
  });
}
