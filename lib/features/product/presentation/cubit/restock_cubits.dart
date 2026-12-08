import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/presentation/load_state.dart';
import '../../../../core/utils/date_range.dart';
import '../../domain/entities/restock.dart';
import '../../domain/repositories/restock_repository.dart';

/// Riwayat Restok for a period.
class RestockHistoryCubit extends PeriodCubit<List<Restock>> {
  RestockHistoryCubit(this.repository) : super(DateRange.thisMonth());

  final RestockRepository repository;

  @override
  Future<Either<Failure, List<Restock>>> fetch(DateRange range) =>
      repository.getRestocks(range);
}
