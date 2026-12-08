import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../customer/presentation/widgets/customer_picker_sheet.dart';
import '../../../product/presentation/bloc/product_bloc.dart';
import '../../../sales/domain/entities/payment_method.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/presentation/cubit/checkout_cubit.dart';
import '../../../sales/presentation/pages/invoice_page.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../bloc/billing_bloc.dart';

/// Payment: choose Tunai / QRIS/Bank Transfer / Kasbon, save the sale, then
/// print or share. The cashier can also cancel the whole transaction.
/// Needs a [CheckoutCubit] and a CustomersCubit above it.
class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CheckoutCubit, CheckoutState>(
      listenWhen: (prev, curr) =>
          curr.message != null ||
          (prev.status != CheckoutStatus.completed &&
              curr.status == CheckoutStatus.completed),
      listener: (context, state) {
        if (state.status == CheckoutStatus.completed && state.message == null) {
          // Sale is saved: empty the cart and refresh stock numbers.
          context.read<BillingBloc>().add(ClearCartEvent());
          context.read<ProductBloc>().add(LoadProducts());
        }
        if (state.message != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(state.message!),
            backgroundColor: state.messageIsError ? Colors.red : Colors.green,
          ));
        }
      },
      builder: (context, state) {
        final completed = state.status == CheckoutStatus.completed;
        return PopScope(
          // After saving, "back" starts a new transaction from the cashier.
          canPop: !completed,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) context.go('/');
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(completed ? 'Transaksi Berhasil' : 'Pembayaran'),
              leading: IconButton(
                icon: Icon(completed ? Icons.close : Icons.chevron_left,
                    size: 28, color: AppTheme.primaryColor),
                onPressed: () => completed ? context.go('/') : context.pop(),
              ),
              actions: [
                if (!completed)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    onPressed: state.status == CheckoutStatus.saving
                        ? null
                        : () => _confirmCancel(context),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Batal'),
                  ),
              ],
            ),
            body: completed
                ? _SuccessView(sale: state.sale!)
                : const _PaymentForm(),
          ),
        );
      },
    );
  }
}

/// Asks before throwing the cart away, then goes back to the cashier.
Future<void> _confirmCancel(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Batalkan transaksi?'),
      content: const Text(
          'Semua barang di keranjang akan dihapus dan transaksi tidak '
          'disimpan.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Kembali'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Ya, Batalkan'),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    context.read<BillingBloc>().add(ClearCartEvent());
    context.go('/');
  }
}

class _PaymentForm extends StatelessWidget {
  const _PaymentForm();

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<BillingBloc>().state;
    final checkout = context.watch<CheckoutCubit>().state;
    final total = cart.totalAmount;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              _OrderSummary(cart: cart),
              const _SectionTitle('Metode Pembayaran'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<PaymentMethod>(
                  showSelectedIcon: false,
                  segments: [
                    for (final (method, icon) in const [
                      (PaymentMethod.cash, Icons.payments_outlined),
                      (PaymentMethod.qris, Icons.qr_code_2),
                      (PaymentMethod.kasbon, Icons.menu_book_outlined),
                    ])
                      ButtonSegment(
                        value: method,
                        label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon),
                              Text(method.label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2),
                            ],
                          ),
                        ),
                      ),
                  ],
                  selected: {checkout.method},
                  onSelectionChanged: (s) =>
                      context.read<CheckoutCubit>().selectMethod(s.first),
                ),
              ),
              const SizedBox(height: 8),
              switch (checkout.method) {
                PaymentMethod.cash => _CashInput(total: total),
                PaymentMethod.qris => const InfoCard(
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: AppTheme.primaryColor),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                              'Pastikan pembayaran QRIS/transfer bank sudah '
                              'masuk sebelum menyimpan transaksi.'),
                        ),
                      ],
                    ),
                  ),
                PaymentMethod.kasbon => _KasbonCustomer(total: total),
              },
            ],
          ),
        ),
        PrimaryButton(
          onPressed: checkout.canSubmit(total) &&
                  checkout.status == CheckoutStatus.editing
              ? () => context.read<CheckoutCubit>().submit(cart.cartItems)
              : null,
          isLoading: checkout.status == CheckoutStatus.saving,
          icon: Icons.check_circle,
          label: 'Simpan Transaksi • ${formatRupiah(total)}',
        ),
      ],
    );
  }
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.cart});

  final BillingState cart;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      child: Column(
        children: [
          for (final item in cart.cartItems)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.product.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                            '${item.quantity} x ${formatRupiah(item.product.price)}',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                  Text(formatRupiah(item.total),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          const Divider(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('TOTAL (${cart.itemCount} barang)',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[500],
                        letterSpacing: 1)),
              ),
              Text(formatRupiah(cart.totalAmount),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}

class _CashInput extends StatefulWidget {
  const _CashInput({required this.total});

  final int total;

  @override
  State<_CashInput> createState() => _CashInputState();
}

class _CashInputState extends State<_CashInput> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    final paid = context.read<CheckoutCubit>().state.amountPaid;
    if (paid > 0) _controller.text = formatThousands(paid);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _set(int amount) {
    _controller.text = formatThousands(amount);
    context.read<CheckoutCubit>().setAmountPaid(amount);
  }

  /// "Uang pas" plus the next common notes above the total.
  List<int> get _suggestions {
    final total = widget.total;
    final options = <int>{total};
    for (final note in [5000, 10000, 20000, 50000, 100000]) {
      final rounded = ((total + note - 1) ~/ note) * note;
      if (rounded > total) options.add(rounded);
    }
    return options.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final paid = context.watch<CheckoutCubit>().state.amountPaid;
    final diff = paid - widget.total;

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Uang Diterima',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              RupiahInputFormatter(),
            ],
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            decoration: const InputDecoration(prefixText: 'Rp '),
            onChanged: (v) => context
                .read<CheckoutCubit>()
                .setAmountPaid(parseRupiah(v) ?? 0),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, amount) in _suggestions.indexed)
                ActionChip(
                  label: Text(i == 0 ? 'Uang pas' : formatRupiah(amount)),
                  onPressed: () => _set(amount),
                ),
            ],
          ),
          const Divider(height: 28),
          Row(
            children: [
              Text(diff >= 0 ? 'Kembalian' : 'Kurang',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              Text(
                formatRupiah(diff.abs()),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: diff >= 0 ? Colors.green[700] : Colors.red,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KasbonCustomer extends StatelessWidget {
  const _KasbonCustomer({required this.total});

  final int total;

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<CheckoutCubit>().state.customer;
    return InfoCard(
      onTap: () async {
        final picked = await showCustomerPicker(context);
        if (picked != null && context.mounted) {
          context.read<CheckoutCubit>().selectCustomer(picked);
        }
      },
      child: customer == null
          ? const Row(
              children: [
                Icon(Icons.person_search, color: AppTheme.primaryColor),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Pilih pelanggan',
                      style: TextStyle(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w600)),
                ),
                Icon(Icons.chevron_right, color: Colors.grey),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person, color: AppTheme.primaryColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(customer.customer.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    const Text('Ganti',
                        style: TextStyle(color: AppTheme.primaryColor)),
                  ],
                ),
                const Divider(height: 24),
                AmountRow(
                    'Kasbon sebelumnya', formatRupiah(customer.outstanding)),
                AmountRow('Transaksi ini', formatRupiah(total)),
                AmountRow(
                    'Total kasbon', formatRupiah(customer.outstanding + total),
                    bold: true, color: Colors.orange[800]),
              ],
            ),
    );
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final checkout = context.watch<CheckoutCubit>().state;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            children: [
              Icon(Icons.check_circle, color: Colors.green[600], size: 72),
              const SizedBox(height: 12),
              Text(sale.receiptNo,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[600])),
              const SizedBox(height: 4),
              Text(formatRupiah(sale.total),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              InfoCard(
                child: Column(
                  children: [
                    AmountRow('Metode', sale.paymentMethod.label),
                    if (sale.paymentMethod == PaymentMethod.cash) ...[
                      AmountRow('Uang diterima', formatRupiah(sale.amountPaid)),
                      AmountRow('Kembalian', formatRupiah(sale.change),
                          bold: true, color: Colors.green[700]),
                    ],
                    if (sale.paymentMethod == PaymentMethod.kasbon)
                      AmountRow('Pelanggan', sale.customerName ?? '-',
                          bold: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16))),
            onPressed: checkout.isPrinting
                ? null
                : () {
                    final shop = context.read<ShopBloc>().state;
                    if (shop is ShopLoaded) {
                      context.read<CheckoutCubit>().printReceipt(shop.shop);
                    }
                  },
            icon: checkout.isPrinting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.print),
            label: const Text('Cetak Struk'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16))),
            onPressed: () {
              final shop = context.read<ShopBloc>().state;
              openInvoice(context,
                  shop is ShopLoaded ? shop.shop : const Shop(), sale);
            },
            icon: const Icon(Icons.share),
            label: const Text('Struk Digital (Bagikan)'),
          ),
        ),
        PrimaryButton(
          onPressed: () => context.go('/'),
          icon: Icons.add_shopping_cart,
          label: 'Transaksi Baru',
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(text.toUpperCase(),
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey[500],
              letterSpacing: 1)),
    );
  }
}
