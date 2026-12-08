import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../entities/restock.dart';
import '../repositories/restock_repository.dart';

/// Records goods bought to resell.
class RestockProductUseCase {
  RestockProductUseCase(this.repository, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final RestockRepository repository;
  final DateTime Function() _clock;

  Future<Either<Failure, Restock>> call(NewRestock restock) async {
    if (restock.quantity <= 0) {
      return const Left(ValidationFailure('Jumlah harus lebih dari 0'));
    }
    if (restock.unitCost < 0) {
      return const Left(ValidationFailure('Harga modal tidak boleh minus'));
    }
    return repository.restock(restock, at: _clock());
  }
}
