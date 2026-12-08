import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../entities/customer.dart';

abstract class CustomerRepository {
  /// All customers with kasbon totals, those who owe most first.
  Future<Either<Failure, List<CustomerBalance>>> getCustomerBalances();

  Future<Either<Failure, CustomerBalance>> getCustomerBalance(String id);

  Future<Either<Failure, Customer>> addCustomer({
    required String name,
    String phone = '',
    String note = '',
  });

  Future<Either<Failure, void>> updateCustomer(Customer customer);

  /// Kasbon sales and payments, newest first.
  Future<Either<Failure, List<KasbonEntry>>> getKasbonHistory(String id);

  /// Records a payment in the cash book against the customer's kasbon.
  Future<Either<Failure, void>> recordPayment({
    required String customerId,
    required int amount,
    required CashAccount account,
    required DateTime date,
    String note = '',
  });
}
