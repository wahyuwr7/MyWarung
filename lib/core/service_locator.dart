import 'package:get_it/get_it.dart';
import 'database/app_database.dart';
import 'database/legacy_hive_migration.dart';
import 'services/file_share_service.dart';
import '../features/backup/data/backup_repository.dart';
import '../../features/billing/presentation/bloc/billing_bloc.dart';
import '../../features/product/data/repositories/product_repository_impl.dart';
import '../../features/product/domain/repositories/product_repository.dart';
import '../../features/product/domain/usecases/product_usecases.dart';
import '../../features/product/presentation/bloc/product_bloc.dart';
import '../features/product/data/repositories/restock_repository_impl.dart';
import '../features/product/domain/repositories/restock_repository.dart';
import '../features/product/domain/usecases/restock_usecases.dart';
import '../features/product/presentation/cubit/restock_cubits.dart';
import '../../features/shop/data/repositories/shop_repository_impl.dart';
import '../../features/shop/domain/repositories/shop_repository.dart';
import '../../features/shop/domain/usecases/shop_usecases.dart';
import '../../features/shop/presentation/bloc/shop_bloc.dart';
import '../../features/settings/data/repositories/printer_repository_impl.dart';
import '../../features/settings/domain/repositories/printer_repository.dart';
import '../../features/settings/presentation/bloc/printer_bloc.dart';

import '../features/customer/data/repositories/customer_repository_impl.dart';
import '../features/customer/domain/repositories/customer_repository.dart';
import '../features/customer/domain/usecases/customer_usecases.dart';
import '../features/customer/presentation/cubit/customer_cubits.dart';
import '../features/finance/data/repositories/finance_repository_impl.dart';
import '../features/finance/domain/repositories/finance_repository.dart';
import '../features/finance/domain/usecases/finance_usecases.dart';
import '../features/finance/presentation/cubit/finance_cubits.dart';
import '../features/sales/data/repositories/sale_repository_impl.dart';
import '../features/sales/domain/repositories/sale_repository.dart';
import '../features/sales/domain/usecases/sale_usecases.dart';
import '../features/sales/presentation/cubit/checkout_cubit.dart';
import '../features/sales/presentation/cubit/sales_cubits.dart';

final sl = GetIt.instance;

Future<void> init() async {
  // Core - Database
  sl.registerLazySingleton<AppDatabase>(() => AppDatabase());
  sl.registerLazySingleton(() => LegacyHiveMigration(sl()));
  sl.registerLazySingleton(() => FileShareService());
  sl.registerLazySingleton(() => BackupRepository(sl()));

  // Features - Product
  // Bloc
  sl.registerFactory(
    () => ProductBloc(
      getProductsUseCase: sl(),
      addProductUseCase: sl(),
      updateProductUseCase: sl(),
      deleteProductUseCase: sl(),
    ),
  );

  sl.registerFactory(
    () => ShopBloc(
      getShopUseCase: sl(),
      updateShopUseCase: sl(),
    ),
  );

  sl.registerFactory(
    () => BillingBloc(getProductByBarcodeUseCase: sl()),
  );

  sl.registerFactory(
    () => PrinterBloc(
      repository: sl(),
    ),
  );

  // Use cases
  sl.registerLazySingleton(() => GetProductsUseCase(sl()));
  sl.registerLazySingleton(() => AddProductUseCase(sl()));
  sl.registerLazySingleton(() => UpdateProductUseCase(sl()));
  sl.registerLazySingleton(() => DeleteProductUseCase(sl()));
  sl.registerLazySingleton(() => GetProductByBarcodeUseCase(sl()));

  // Repository
  sl.registerLazySingleton<ProductRepository>(
    () => ProductRepositoryImpl(sl()),
  );

  // Restock
  sl.registerLazySingleton<RestockRepository>(
      () => RestockRepositoryImpl(sl()));
  sl.registerLazySingleton(() => RestockProductUseCase(sl()));
  sl.registerFactory(() => RestockHistoryCubit(sl()));

  // Features - Shop
  // Use cases
  sl.registerLazySingleton(() => GetShopUseCase(sl()));
  sl.registerLazySingleton(() => UpdateShopUseCase(sl()));

  // Repository
  sl.registerLazySingleton<ShopRepository>(
    () => ShopRepositoryImpl(sl()),
  );

  // Features - Settings / Printer
  sl.registerLazySingleton<PrinterRepository>(
    () => PrinterRepositoryImpl(sl()),
  );

  // Features - Sales
  sl.registerLazySingleton<SaleRepository>(() => SaleRepositoryImpl(sl()));
  sl.registerLazySingleton(() => CompleteSaleUseCase(sl()));
  sl.registerFactory(
      () => CheckoutCubit(completeSale: sl(), printerRepository: sl()));
  sl.registerFactory(() => SalesHistoryCubit(sl()));
  sl.registerFactoryParam<SaleDetailCubit, String, void>(
      (saleId, _) => SaleDetailCubit(sl(), sl(), saleId));

  // Features - Customers / Kasbon
  sl.registerLazySingleton<CustomerRepository>(
      () => CustomerRepositoryImpl(sl()));
  sl.registerLazySingleton(() => RecordKasbonPaymentUseCase(sl()));
  sl.registerFactory(() => CustomersCubit(sl()));
  sl.registerFactoryParam<CustomerDetailCubit, String, void>(
      (customerId, _) => CustomerDetailCubit(sl(), sl(), customerId));

  // Features - Finance (Buku Kas, Laba Rugi)
  sl.registerLazySingleton<FinanceRepository>(
      () => FinanceRepositoryImpl(sl()));
  sl.registerLazySingleton(() => AddCashEntryUseCase(sl()));
  sl.registerFactory(() => FinanceSummaryCubit(sl()));
  sl.registerFactory(() => ProfitLossCubit(sl()));
  sl.registerFactory(() => CashBookCubit(sl(), sl()));
}
