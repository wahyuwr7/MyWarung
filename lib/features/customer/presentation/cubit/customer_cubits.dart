import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/presentation/load_state.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../../domain/entities/customer.dart';
import '../../domain/repositories/customer_repository.dart';
import '../../domain/usecases/customer_usecases.dart';

/// All customers with their kasbon balance.
class CustomersCubit extends DataCubit<List<CustomerBalance>> {
  CustomersCubit(this.repository);

  final CustomerRepository repository;

  @override
  Future<Either<Failure, List<CustomerBalance>>> fetch() =>
      repository.getCustomerBalances();

  /// Adds a customer and reloads. Returns the new customer's balance, or a
  /// failure.
  Future<Either<Failure, CustomerBalance>> addCustomer(
      {required String name, String phone = ''}) async {
    final added = await repository.addCustomer(name: name, phone: phone);
    return added.fold(Left.new, (c) async {
      await load();
      return Right(CustomerBalance(customer: c, totalKasbon: 0, totalPaid: 0));
    });
  }
}

class CustomerDetail extends Equatable {
  const CustomerDetail(this.balance, this.history);

  final CustomerBalance balance;
  final List<KasbonEntry> history;

  @override
  List<Object?> get props => [balance, history];
}

/// One customer: balance, kasbon history and payments.
class CustomerDetailCubit extends DataCubit<CustomerDetail> {
  CustomerDetailCubit(this.repository, this.recordPayment, this.customerId);

  final CustomerRepository repository;
  final RecordKasbonPaymentUseCase recordPayment;
  final String customerId;

  @override
  Future<Either<Failure, CustomerDetail>> fetch() async {
    final balance = await repository.getCustomerBalance(customerId);
    return balance.fold(Left.new, (b) async {
      final history = await repository.getKasbonHistory(customerId);
      return history.map((h) => CustomerDetail(b, h));
    });
  }

  /// Returns an error message, or null on success.
  Future<String?> pay({
    required int amount,
    required CashAccount account,
    String note = '',
  }) async {
    final result = await recordPayment(KasbonPaymentParams(
      customerId: customerId,
      amount: amount,
      account: account,
      date: DateTime.now(),
      note: note,
    ));
    return result.fold((f) => f.message, (_) {
      load();
      return null;
    });
  }

  /// Returns an error message, or null on success.
  Future<String?> update(Customer customer) async {
    final result = await repository.updateCustomer(customer);
    return result.fold((f) => f.message, (_) {
      load();
      return null;
    });
  }
}
