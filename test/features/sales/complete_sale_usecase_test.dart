import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:my_warung/core/error/failure.dart';
import 'package:my_warung/core/utils/date_range.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/sales/domain/repositories/sale_repository.dart';
import 'package:my_warung/features/sales/domain/usecases/sale_usecases.dart';

/// Records what the use case asks the repository to save.
class RecordingSaleRepository implements SaleRepository {
  NewSale? sale;
  int? amountPaid;
  int? change;

  @override
  Future<Either<Failure, Sale>> createSale({
    required NewSale sale,
    required int amountPaid,
    required int change,
    required DateTime at,
  }) async {
    this.sale = sale;
    this.amountPaid = amountPaid;
    this.change = change;
    return Right(Sale(
        id: 's1',
        receiptNo: 'TRX',
        createdAt: at,
        total: sale.total,
        totalCost: sale.totalCost,
        paymentMethod: sale.paymentMethod,
        amountPaid: amountPaid,
        change: change));
  }

  @override
  Future<Either<Failure, Sale>> getSale(String id) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<Sale>>> getSales(DateRange range,
          {PaymentMethod? method}) =>
      throw UnimplementedError();
}

void main() {
  late RecordingSaleRepository repo;
  late CompleteSaleUseCase useCase;

  const lines = [
    SaleLine(
        productName: 'Indomie', unitPrice: 3500, unitCost: 3000, quantity: 2)
  ];

  setUp(() {
    repo = RecordingSaleRepository();
    useCase = CompleteSaleUseCase(repo);
  });

  test('cash: change is what was handed over minus the total', () async {
    await useCase(const NewSale(
        lines: lines, paymentMethod: PaymentMethod.cash, amountPaid: 10000));

    expect(repo.amountPaid, 10000);
    expect(repo.change, 3000);
  });

  test('cash: exact amount gives no change', () async {
    await useCase(const NewSale(
        lines: lines, paymentMethod: PaymentMethod.cash, amountPaid: 7000));

    expect(repo.change, 0);
  });

  test('cash: paying less than the total is refused', () async {
    final result = await useCase(const NewSale(
        lines: lines, paymentMethod: PaymentMethod.cash, amountPaid: 5000));

    expect(result.getLeft().toNullable(), isA<ValidationFailure>());
    expect(repo.sale, isNull);
  });

  test('QRIS: paid exactly the total', () async {
    await useCase(
        const NewSale(lines: lines, paymentMethod: PaymentMethod.qris));

    expect(repo.amountPaid, 7000);
    expect(repo.change, 0);
  });

  test('kasbon: needs a customer', () async {
    final result = await useCase(
        const NewSale(lines: lines, paymentMethod: PaymentMethod.kasbon));

    expect(result.getLeft().toNullable(), isA<ValidationFailure>());
  });

  test('kasbon: nothing is paid now', () async {
    await useCase(const NewSale(
        lines: lines, paymentMethod: PaymentMethod.kasbon, customerId: 'c1'));

    expect(repo.amountPaid, 0);
    expect(repo.change, 0);
  });

  test('empty cart is refused', () async {
    final result = await useCase(
        const NewSale(lines: [], paymentMethod: PaymentMethod.qris));

    expect(result.getLeft().toNullable(), isA<ValidationFailure>());
  });
}
