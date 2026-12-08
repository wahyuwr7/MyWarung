import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/payment_method.dart';
import '../entities/sale.dart';
import '../repositories/sale_repository.dart';

/// Checks a checkout and saves it.
///
/// Rules:
/// - the cart can't be empty and quantities must be positive;
/// - cash: the amount handed over must cover the total, change is returned;
/// - QRIS: paid exactly the total;
/// - kasbon: a customer must be chosen, nothing is paid now.
class CompleteSaleUseCase implements UseCase<Sale, NewSale> {
  CompleteSaleUseCase(this.repository, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final SaleRepository repository;
  final DateTime Function() _clock;

  @override
  Future<Either<Failure, Sale>> call(NewSale params) async {
    if (params.lines.isEmpty) {
      return const Left(ValidationFailure('Keranjang masih kosong'));
    }
    if (params.lines.any((l) => l.quantity <= 0)) {
      return const Left(ValidationFailure('Jumlah barang harus lebih dari 0'));
    }

    final total = params.total;
    late final int amountPaid;
    switch (params.paymentMethod) {
      case PaymentMethod.cash:
        if (params.amountPaid < total) {
          return const Left(ValidationFailure('Uang yang dibayar kurang'));
        }
        amountPaid = params.amountPaid;
      case PaymentMethod.qris:
        amountPaid = total;
      case PaymentMethod.kasbon:
        if (params.customerId == null) {
          return const Left(ValidationFailure('Pilih pelanggan untuk kasbon'));
        }
        amountPaid = 0;
    }

    return repository.createSale(
      sale: params,
      amountPaid: amountPaid,
      change:
          params.paymentMethod == PaymentMethod.cash ? amountPaid - total : 0,
      at: _clock(),
    );
  }
}
