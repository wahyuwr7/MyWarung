import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/presentation/load_state.dart';
import '../../../../core/utils/date_range.dart';
import '../../../settings/domain/repositories/printer_repository.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/entities/sale.dart';
import '../../domain/repositories/sale_repository.dart';

/// Sales list for a period.
class SalesHistoryCubit extends PeriodCubit<List<Sale>> {
  SalesHistoryCubit(this.repository) : super(DateRange.today());

  final SaleRepository repository;

  @override
  Future<Either<Failure, List<Sale>>> fetch(DateRange range) =>
      repository.getSales(range);
}

/// One sale with its lines.
class SaleDetailCubit extends DataCubit<Sale> {
  SaleDetailCubit(this.repository, this.printerRepository, this.saleId);

  final SaleRepository repository;
  final PrinterRepository printerRepository;
  final String saleId;

  @override
  Future<Either<Failure, Sale>> fetch() => repository.getSale(saleId);

  /// Reprints the receipt. Returns an error message, or null on success.
  Future<String?> reprint(Shop shop) async {
    final sale = state.data;
    if (sale == null) return 'Transaksi belum dimuat';
    return printerRepository.printSale(shop, sale);
  }
}
