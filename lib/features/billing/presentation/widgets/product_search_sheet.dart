import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../product/domain/entities/product.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../bloc/billing_bloc.dart';

/// Products matching [query] by name or barcode, best match first:
/// exact barcode, then names starting with the query, names containing it,
/// names starting with its first word, then the rest.
/// Every word of the query must appear (e.g. "mie goreng" finds
/// "Indomie Mi Goreng" only if both words are in it).
List<Product> searchProducts(List<Product> products, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) {
    return [...products]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
  final words = q.split(RegExp(r'\s+'));
  int rank(Product p) {
    final name = p.name.toLowerCase();
    if (p.barcode.toLowerCase() == q) return 0;
    if (name.startsWith(q)) return 1;
    if (name.contains(q)) return 2;
    if (name.startsWith(words.first)) return 3;
    return 4;
  }

  final matches = products.where((p) {
    final name = p.name.toLowerCase();
    final barcode = p.barcode.toLowerCase();
    return barcode.contains(q) || words.every(name.contains);
  }).toList()
    ..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return matches;
}

/// Find products by name or barcode and add them to the cart by hand, for
/// goods without a barcode or with one the camera can't read.
Future<void> showProductSearch(BuildContext context) {
  context.read<ProductBloc>().add(LoadProducts()); // fresh stock numbers
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: context.read<ProductBloc>()),
        BlocProvider.value(value: context.read<BillingBloc>()),
      ],
      child: const ProductSearchSheet(),
    ),
  );
}

class ProductSearchSheet extends StatefulWidget {
  const ProductSearchSheet({super.key});

  @override
  State<ProductSearchSheet> createState() => _ProductSearchSheetState();
}

class _ProductSearchSheetState extends State<ProductSearchSheet> {
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _add(Product product) =>
      context.read<BillingBloc>().add(AddProductToCartEvent(product));

  /// Enter on the keyboard adds the product when the search points at one,
  /// e.g. a barcode typed in full.
  void _submit(List<Product> results) {
    final q = _query.text.trim().toLowerCase();
    final exact =
        results.where((p) => p.barcode.toLowerCase() == q).firstOrNull;
    final pick = exact ?? (results.length == 1 ? results.single : null);
    if (pick != null && pick.stock > 0) {
      _add(pick);
      _query.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductBloc>().state;
    final cart = context.watch<BillingBloc>().state;
    final results = searchProducts(products.products, _query.text);
    final inCart = {
      for (final item in cart.cartItems) item.product.id: item.quantity
    };

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      // The app's sheets have a transparent background (see AppTheme), so
      // this one paints its own.
      child: Material(
        color: AppTheme.backgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.85,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Tambah Produk Manual',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _query,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _submit(results),
                      decoration: InputDecoration(
                        hintText: 'Cari nama atau barcode',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _query.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Hapus',
                                icon: const Icon(Icons.clear),
                                onPressed: _query.clear,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (results) {
                  _
                      when products.status == ProductStatus.loading &&
                          products.products.isEmpty =>
                    const Center(child: CircularProgressIndicator()),
                  [] => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          products.products.isEmpty
                              ? 'Belum ada produk. Tambahkan di Pengaturan → '
                                  'Produk.'
                              : 'Produk "${_query.text.trim()}" tidak ditemukan',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ),
                    ),
                  _ => ListView.separated(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: results.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 16),
                      itemBuilder: (context, i) => _ProductRow(
                        product: results[i],
                        inCart: inCart[results[i].id] ?? 0,
                        onAdd: () => _add(results[i]),
                      ),
                    ),
                },
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50)),
                    onPressed: () => Navigator.pop(context),
                    child: Text(cart.cartItems.isEmpty
                        ? 'Tutup'
                        : 'Selesai • ${cart.itemCount} barang • '
                            '${formatRupiah(cart.totalAmount)}'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({
    required this.product,
    required this.inCart,
    required this.onAdd,
  });

  final Product product;
  final int inCart;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final soldOut = product.stock <= 0;
    final full = inCart >= product.stock;
    return ListTile(
      enabled: !full,
      onTap: full ? null : onAdd,
      title: Text(product.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${formatRupiah(product.price)} • '
        '${soldOut ? 'Stok habis' : 'Stok ${product.stock}'}\n'
        '${product.barcode}',
        style: TextStyle(
            fontSize: 12, color: soldOut ? Colors.red : Colors.grey[600]),
      ),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (inCart > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('${inCart}x',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor)),
            ),
          IconButton(
            tooltip: soldOut
                ? 'Stok habis'
                : full
                    ? 'Semua stok sudah di keranjang'
                    : 'Tambah ${product.name}',
            icon: Icon(Icons.add_circle,
                color: full ? Colors.grey[300] : AppTheme.primaryColor,
                size: 30),
            onPressed: full ? null : onAdd,
          ),
        ],
      ),
    );
  }
}
