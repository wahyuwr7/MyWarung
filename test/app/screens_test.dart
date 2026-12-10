import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:my_warung/config/routes/app_routes.dart';
import 'package:my_warung/core/database/app_database.dart';
import 'package:my_warung/core/service_locator.dart' as di;
import 'package:my_warung/core/theme/app_theme.dart';
import 'package:my_warung/features/billing/presentation/bloc/billing_bloc.dart';
import 'package:my_warung/features/customer/domain/repositories/customer_repository.dart';
import 'package:my_warung/features/finance/domain/entities/cash_enums.dart';
import 'package:my_warung/features/finance/domain/entities/finance.dart';
import 'package:my_warung/features/finance/domain/repositories/finance_repository.dart';
import 'package:my_warung/features/product/domain/entities/product.dart';
import 'package:my_warung/features/product/domain/repositories/product_repository.dart';
import 'package:my_warung/features/sales/domain/entities/payment_method.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/sales/domain/repositories/sale_repository.dart';
import 'package:my_warung/main.dart';

/// Renders each screen of the real app (router, blocs, in-memory SQLite) on
/// a phone-sized screen. Fails on layout errors such as overflows.
void main() {
  late AppDatabase db;
  late String customerId;
  late String saleId;

  const indomie = Product(
      id: 'indomie',
      name: 'Indomie Goreng',
      barcode: '111',
      price: 3500,
      costPrice: 3000,
      stock: 20);

  setUpAll(() async {
    AppTheme.useGoogleFonts = false;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    Intl.defaultLocale = 'id_ID';
    await initializeDateFormatting('id_ID');
  });

  /// Test devices have no camera: the scanner plugin answers as if the
  /// camera failed to start, so the cashier screen shows its error view.
  void fakeCamera() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const prefix = 'dev.steenbakker.mobile_scanner/scanner';
    messenger.setMockMethodCallHandler(const MethodChannel('$prefix/method'),
        (call) async {
      switch (call.method) {
        case 'state':
          return 1; // permission granted
        case 'start':
          throw PlatformException(
              code: 'MOBILE_SCANNER_GENERIC_ERROR', message: 'No camera');
        default:
          return null;
      }
    });
    for (final name in ['event', 'deviceOrientation']) {
      messenger.setMockMethodCallHandler(
          MethodChannel('$prefix/$name'), (_) async => null);
    }
  }

  setUp(() async {
    fakeCamera();
    await di.sl.reset();
    await di.init();
    db = AppDatabase(NativeDatabase.memory());
    di.sl.allowReassignment = true;
    di.sl.registerSingleton<AppDatabase>(db);

    await di.sl<ProductRepository>().addProduct(indomie);
    customerId = (await di
            .sl<CustomerRepository>()
            .addCustomer(name: 'Budi Santoso', phone: '0812'))
        .getOrElse((f) => throw StateError(f.message))
        .id;
    final now = DateTime.now();
    final sale = await di.sl<SaleRepository>().createSale(
        sale: NewSale(
          lines: const [
            SaleLine(
                productId: 'indomie',
                productName: 'Indomie Goreng',
                unitPrice: 3500,
                unitCost: 3000,
                quantity: 3)
          ],
          paymentMethod: PaymentMethod.kasbon,
          customerId: customerId,
        ),
        amountPaid: 0,
        change: 0,
        at: now);
    saleId = sale.getOrElse((f) => throw StateError(f.message)).id;
    await di.sl<FinanceRepository>().addCashEntry(NewCashEntry(
        date: now,
        account: CashAccount.cash,
        direction: CashDirection.outflow,
        category: CashCategory.utilities,
        amount: 50000,
        note: 'Token listrik'));
  });

  tearDown(() => db.close());

  Future<void> openScreen(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(1080, 2340); // ~393 x 851 dp
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MyApp(
      routerOverride: GoRouter(
          initialLocation: location, routes: router.configuration.routes),
    ));
    // Let drift queries (run on a timer) and animations finish.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('Keuangan home shows today and balances', (tester) async {
    await openScreen(tester, '/finance');

    expect(find.text('Penjualan hari ini'), findsOneWidget);
    // Today's revenue and kasbon owed are both Rp10.500 here.
    expect(find.text('Rp10.500'), findsNWidgets(2));
    expect(find.text('Riwayat Transaksi'), findsOneWidget);
    expect(find.text('Kasbon belum lunas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Riwayat Transaksi lists the sale', (tester) async {
    await openScreen(tester, '/finance/sales');

    expect(find.textContaining('TRX-'), findsOneWidget);
    expect(find.text('Kasbon'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Detail Transaksi shows lines and profit', (tester) async {
    await openScreen(tester, '/finance/sales/$saleId');

    expect(find.text('Indomie Goreng'), findsOneWidget);
    expect(find.text('Laba kotor'), findsOneWidget);
    expect(find.text('Rp1.500'), findsOneWidget); // (3500-3000) x 3
    expect(tester.takeException(), isNull);
  });

  testWidgets('Buku Kas shows the expense and opens the add form',
      (tester) async {
    await openScreen(tester, '/finance/cashbook');

    expect(find.text('Listrik & Air'), findsOneWidget);
    expect(find.text('Saldo akhir'), findsOneWidget);

    await tester.tap(find.text('Catat Kas'));
    await tester.pumpAndSettle();
    expect(find.text('Uang Keluar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Laba Rugi shows the statement', (tester) async {
    await openScreen(tester, '/finance/profit-loss');

    expect(find.text('Laba Kotor'), findsOneWidget);
    expect(find.text('Harga Pokok Penjualan (HPP)'), findsOneWidget);
    expect(find.text('RUGI BERSIH'), findsOneWidget); // 1.500 - 50.000
    expect(tester.takeException(), isNull);
  });

  testWidgets('Kasbon list and customer detail', (tester) async {
    await openScreen(tester, '/customers');
    expect(find.text('Budi Santoso'), findsOneWidget);

    await tester.tap(find.text('Budi Santoso'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
    expect(find.text('Sisa kasbon'), findsOneWidget);
    expect(find.text('Terima Pembayaran'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkout: pay cash with "Uang pas" and save', (tester) async {
    await openScreen(tester, '/shop'); // any screen with the app blocs
    final context = tester.element(find.byType(Scaffold).first);
    context.read<BillingBloc>()
      ..add(const AddProductToCartEvent(indomie))
      ..add(const AddProductToCartEvent(indomie));
    GoRouter.of(context).push('/checkout');
    await tester.pumpAndSettle();

    expect(find.text('Pembayaran'), findsOneWidget);
    expect(find.text('Kurang'), findsOneWidget);

    await tester.tap(find.text('Uang pas'));
    await tester.pumpAndSettle();
    expect(find.text('Kembalian'), findsOneWidget);

    await tester.tap(find.textContaining('Simpan Transaksi'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }

    expect(find.text('Transaksi Berhasil'), findsOneWidget);
    expect(find.text('Cetak Struk'), findsOneWidget);
    expect(find.text('Struk Digital (Bagikan)'), findsOneWidget);
    expect(context.read<BillingBloc>().state.cartItems, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkout: kasbon asks for a customer', (tester) async {
    await openScreen(tester, '/shop');
    final context = tester.element(find.byType(Scaffold).first);
    context.read<BillingBloc>().add(const AddProductToCartEvent(indomie));
    GoRouter.of(context).push('/checkout');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kasbon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih pelanggan'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
    expect(find.text('Pilih Pelanggan'), findsOneWidget);
    await tester.tap(find.text('Budi Santoso'));
    await tester.pumpAndSettle();

    expect(find.text('Kasbon sebelumnya'), findsOneWidget);
    expect(find.text('Rp10.500'), findsOneWidget); // owed before this sale
    expect(tester.takeException(), isNull);
  });

  testWidgets('product form has cost price and stock', (tester) async {
    await openScreen(tester, '/products/add');

    expect(find.text('Harga Modal (per barang)'), findsOneWidget);
    expect(find.text('Stok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('Catat Kas: record a transport expense', (tester) async {
    await openScreen(tester, '/finance/cashbook');

    await tester.tap(find.text('Catat Kas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kategori'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport').last);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Jumlah'), '15000');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await settle(tester);

    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('-Rp15.000'), findsOneWidget);
    // No money came in, so total out and closing balance are both -65.000.
    expect(find.text('-Rp65.000'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Terima Pembayaran pays off the kasbon', (tester) async {
    await openScreen(tester, '/customers/$customerId');

    await tester.tap(find.text('Terima Pembayaran'));
    await tester.pumpAndSettle();
    // Pre-filled with the full amount owed.
    expect(find.widgetWithText(TextFormField, '10.500'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await settle(tester);

    expect(find.text('Rp0'), findsOneWidget); // sisa kasbon
    expect(find.text('Terima Pembayaran'), findsNothing);
    expect(find.textContaining('Bayar (Kas Tunai)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<BuildContext> openCheckout(WidgetTester tester) async {
    await openScreen(tester, '/shop'); // any screen with the app blocs
    final context = tester.element(find.byType(Scaffold).first);
    context.read<BillingBloc>().add(const AddProductToCartEvent(indomie));
    GoRouter.of(context).push('/checkout');
    await tester.pumpAndSettle();
    return context;
  }

  testWidgets('checkout: QRIS/Bank Transfer fits the payment buttons',
      (tester) async {
    await openCheckout(tester);

    await tester.tap(find.text('QRIS/Bank Transfer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('transfer bank sudah masuk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkout: Batal asks first, then empties the cart',
      (tester) async {
    final context = await openCheckout(tester);
    final bloc = context.read<BillingBloc>();

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Batalkan transaksi?'), findsOneWidget);

    // "Kembali" keeps everything.
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(bloc.state.cartItems, hasLength(1));

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, Batalkan'));
    await tester.pumpAndSettle();
    expect(bloc.state.cartItems, isEmpty);
    // Back on the cashier screen.
    expect(find.text('Pembayaran'), findsNothing);
    expect(find.text('Belum ada produk'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cart refuses more than the stock', (tester) async {
    await openScreen(tester, '/shop');
    final context = tester.element(find.byType(Scaffold).first);
    final bloc = context.read<BillingBloc>();
    for (var i = 0; i < 25; i++) {
      bloc.add(const AddProductToCartEvent(indomie));
    }
    await tester.pumpAndSettle();
    expect(bloc.state.cartItems.single.quantity, indomie.stock);
  });

  testWidgets('Restok adds stock and shows in Riwayat Restok',
      (tester) async {
    await openScreen(tester, '/products');
    // 20 in stock, 3 sold as kasbon in setUp.
    expect(find.text('Stok 17'), findsOneWidget);

    await tester.tap(find.byTooltip('Restok'));
    await tester.pumpAndSettle();
    expect(find.text('Restok Barang'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Jumlah masuk'), '10');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Harga modal per pcs'), '3300');
    await tester.pumpAndSettle();
    expect(find.text('17 → 27 pcs'), findsOneWidget);
    expect(find.text('Rp33.000'), findsOneWidget);
    await tester.tap(find.text('Simpan Restok'));
    await settle(tester);

    expect(find.text('Stok 27'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Riwayat Restok'));
    await settle(tester);
    expect(find.text('Riwayat Restok'), findsOneWidget);
    expect(find.text('Indomie Goreng'), findsOneWidget);
    expect(find.textContaining('Stok 17 → 27'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Struk Digital opens from the sale detail', (tester) async {
    await openScreen(tester, '/finance/sales/$saleId');

    await tester.scrollUntilVisible(
        find.text('Struk Digital (Bagikan)'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Struk Digital (Bagikan)'));
    await tester.pumpAndSettle();

    expect(find.text('Struk Digital'), findsOneWidget);
    expect(find.text('Bagikan Gambar'), findsOneWidget);
    expect(find.text('Kasbon (belum lunas)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cadangkan & Pulihkan page', (tester) async {
    await openScreen(tester, '/settings/backup');

    expect(find.text('Simpan ke Google Drive'), findsOneWidget);
    expect(find.text('Simpan ke HP'), findsOneWidget);
    expect(find.text('Pilih File Cadangan'), findsOneWidget);
    expect(find.text('Belum pernah dicadangkan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pengaturan: printer card with connect and disconnect',
      (tester) async {
    await openScreen(tester, '/settings');

    await tester.scrollUntilVisible(find.text('Printer Struk'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Pilih perangkat'), findsOneWidget);
    expect(find.text('Hubungkan'), findsOneWidget);
    expect(find.text('Putuskan'), findsOneWidget);
    expect(find.text('BELUM DIPILIH'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cari produk: add an item without scanning', (tester) async {
    await openScreen(tester, '/');
    final bloc = tester
        .element(find.byType(Scaffold).first)
        .read<BillingBloc>();

    // No camera here: the scanner shows why instead of a bare icon.
    expect(find.text('Kamera gagal dibuka'), findsOneWidget);

    await tester.tap(find.text('Cari produk (nama / barcode)'));
    await settle(tester);
    expect(find.text('Tambah Produk Manual'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'goreng');
    await tester.pumpAndSettle();
    expect(find.text('Indomie Goreng'), findsOneWidget);

    await tester.tap(find.byTooltip('Tambah Indomie Goreng'));
    await tester.tap(find.byTooltip('Tambah Indomie Goreng'));
    await tester.pumpAndSettle();
    expect(find.text('2x'), findsOneWidget);
    expect(find.text('Selesai • 2 barang • Rp7.000'), findsOneWidget);

    // Typing a full barcode and pressing enter adds it too.
    await tester.enterText(find.byType(TextField), '111');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(bloc.state.cartItems.single.quantity, 3);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Produk "zzz" tidak ditemukan'), findsOneWidget);

    await tester.tap(find.textContaining('Selesai'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Produk Manual'), findsNothing);
    expect(find.text('Indomie Goreng'), findsOneWidget); // in the cart
    expect(tester.takeException(), isNull);
  });
}
