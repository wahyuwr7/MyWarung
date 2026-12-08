import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../repositories/customer_repository.dart';

class KasbonPaymentParams {
  const KasbonPaymentParams({
    required this.customerId,
    required this.amount,
    required this.account,
    required this.date,
    this.note = '',
  });

  final String customerId;
  final int amount;
  final CashAccount account;
  final DateTime date;
  final String note;
}

/// Records a kasbon payment; it can't be zero or more than what is owed.
class RecordKasbonPaymentUseCase {
  RecordKasbonPaymentUseCase(this.repository);

  final CustomerRepository repository;

  Future<Either<Failure, void>> call(KasbonPaymentParams params) async {
    if (params.amount <= 0) {
      return const Left(ValidationFailure('Jumlah bayar harus lebih dari 0'));
    }
    final balance = await repository.getCustomerBalance(params.customerId);
    return balance.fold(Left.new, (b) async {
      if (params.amount > b.outstanding) {
        return const Left(
            ValidationFailure('Jumlah bayar melebihi sisa kasbon'));
      }
      return repository.recordPayment(
        customerId: params.customerId,
        amount: params.amount,
        account: params.account,
        date: params.date,
        note: params.note,
      );
    });
  }
}
