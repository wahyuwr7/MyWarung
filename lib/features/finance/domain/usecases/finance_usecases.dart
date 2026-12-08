import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../entities/cash_enums.dart';
import '../entities/finance.dart';
import '../repositories/finance_repository.dart';

/// Adds a cash book entry by hand after checking it makes sense.
class AddCashEntryUseCase {
  AddCashEntryUseCase(this.repository);

  final FinanceRepository repository;

  Future<Either<Failure, CashEntry>> call(NewCashEntry entry) async {
    if (entry.amount <= 0) {
      return const Left(ValidationFailure('Jumlah harus lebih dari 0'));
    }
    if (!CashCategory.manual(entry.direction).contains(entry.category)) {
      return const Left(
          ValidationFailure('Kategori tidak cocok untuk jenis transaksi ini'));
    }
    return repository.addCashEntry(entry);
  }
}
