import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/service_locator.dart';
import '../../features/backup/presentation/pages/backup_page.dart';
import '../../features/billing/presentation/pages/checkout_page.dart';
import '../../features/billing/presentation/pages/home_page.dart';
import '../../features/billing/presentation/pages/scanner_page.dart';
import '../../features/customer/presentation/cubit/customer_cubits.dart';
import '../../features/customer/presentation/pages/customer_detail_page.dart';
import '../../features/customer/presentation/pages/customers_page.dart';
import '../../features/finance/presentation/cubit/finance_cubits.dart';
import '../../features/finance/presentation/pages/cash_book_page.dart';
import '../../features/finance/presentation/pages/finance_home_page.dart';
import '../../features/finance/presentation/pages/profit_loss_page.dart';
import '../../features/product/domain/entities/product.dart';
import '../../features/product/presentation/pages/add_product_page.dart';
import '../../features/product/presentation/pages/edit_product_page.dart';
import '../../features/product/presentation/pages/product_list_page.dart';
import '../../features/product/presentation/cubit/restock_cubits.dart';
import '../../features/product/presentation/pages/restock_history_page.dart';
import '../../features/sales/presentation/cubit/checkout_cubit.dart';
import '../../features/sales/presentation/cubit/sales_cubits.dart';
import '../../features/sales/presentation/pages/sale_detail_page.dart';
import '../../features/sales/presentation/pages/sales_history_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/shop/presentation/pages/shop_details_page.dart';

/// Gives a page a fresh cubit from the service locator.
Widget _withCubit<C extends StateStreamableSource<Object?>>(
        C Function() create, Widget child) =>
    BlocProvider<C>(create: (_) => create(), child: child);

final router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomePage(),
      routes: [
        GoRoute(
          path: 'scanner',
          builder: (context, state) => const ScannerPage(),
        ),
        GoRoute(
          path: 'checkout',
          builder: (context, state) => MultiBlocProvider(
            providers: [
              BlocProvider(create: (_) => sl<CheckoutCubit>()),
              BlocProvider(create: (_) => sl<CustomersCubit>()),
            ],
            child: const CheckoutPage(),
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsPage(),
      routes: [
        GoRoute(
          path: 'backup',
          builder: (context, state) => const BackupPage(),
        ),
      ],
    ),
    GoRoute(
      path: '/products',
      builder: (context, state) => const ProductListPage(),
      routes: [
        GoRoute(
          path: 'add',
          builder: (context, state) => const AddProductPage(),
        ),
        GoRoute(
          path: 'restocks',
          builder: (context, state) => _withCubit(
              () => sl<RestockHistoryCubit>()..load(),
              const RestockHistoryPage()),
        ),
        GoRoute(
          path: 'edit/:id',
          builder: (context, state) {
            final product = state.extra as Product?;
            if (product == null) {
              // If we land here without extra (e.g. deep link), go back to products for now.
              return const ProductListPage();
            }
            return EditProductPage(product: product);
          },
        ),
      ],
    ),
    GoRoute(
      path: '/shop',
      builder: (context, state) => const ShopDetailsPage(),
    ),
    GoRoute(
      path: '/finance',
      builder: (context, state) => _withCubit(
          () => sl<FinanceSummaryCubit>()..load(), const FinanceHomePage()),
      routes: [
        GoRoute(
          path: 'sales',
          builder: (context, state) => _withCubit(
              () => sl<SalesHistoryCubit>()..load(), const SalesHistoryPage()),
          routes: [
            GoRoute(
              path: ':id',
              builder: (context, state) => _withCubit(
                  () => sl<SaleDetailCubit>(param1: state.pathParameters['id']!)
                    ..load(),
                  const SaleDetailPage()),
            ),
          ],
        ),
        GoRoute(
          path: 'cashbook',
          builder: (context, state) => _withCubit(
              () => sl<CashBookCubit>()..load(), const CashBookPage()),
        ),
        GoRoute(
          path: 'profit-loss',
          builder: (context, state) => _withCubit(
              () => sl<ProfitLossCubit>()..load(), const ProfitLossPage()),
        ),
      ],
    ),
    GoRoute(
      path: '/customers',
      builder: (context, state) =>
          _withCubit(() => sl<CustomersCubit>()..load(), const CustomersPage()),
      routes: [
        GoRoute(
          path: ':id',
          builder: (context, state) => _withCubit(
              () => sl<CustomerDetailCubit>(param1: state.pathParameters['id']!)
                ..load(),
              const CustomerDetailPage()),
        ),
      ],
    ),
  ],
);
