import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/payment_method.dart';
import '../../../shop/domain/entities/shop.dart';
import '../../domain/entities/sale.dart';
import 'invoice_page.dart';
import '../cubit/sales_cubits.dart';
import 'sales_history_page.dart';

/// One sale: items, payment, profit, and reprint.
class SaleDetailPage extends StatelessWidget {
  const SaleDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Transaksi'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocBuilder<SaleDetailCubit, DataState<Sale>>(
        builder: (context, state) {
          final sale = state.data;
          if (sale == null) {
            return state.status == LoadStatus.failure
                ? EmptyState(icon: Icons.error_outline, message: state.error!)
                : const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(sale.receiptNo,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                        PaymentBadge(method: sale.paymentMethod),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                        DateFormat('EEEE, d MMMM yyyy • HH:mm', 'id_ID')
                            .format(sale.createdAt),
                        style: TextStyle(color: Colors.grey[600])),
                    if (sale.customerName != null) ...[
                      const SizedBox(height: 4),
                      Text('Pelanggan: ${sale.customerName}'),
                    ],
                  ],
                ),
              ),
              InfoCard(
                child: Column(
                  children: [
                    for (final line in sale.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(line.productName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  Text(
                                      '${line.quantity} x ${formatRupiah(line.unitPrice)}',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600])),
                                ],
                              ),
                            ),
                            Text(formatRupiah(line.total)),
                          ],
                        ),
                      ),
                    const Divider(height: 24),
                    AmountRow('Total', formatRupiah(sale.total), bold: true),
                    if (sale.paymentMethod == PaymentMethod.cash) ...[
                      AmountRow('Uang diterima', formatRupiah(sale.amountPaid)),
                      AmountRow('Kembalian', formatRupiah(sale.change)),
                    ],
                  ],
                ),
              ),
              InfoCard(
                child: Column(
                  children: [
                    AmountRow('Penjualan', formatRupiah(sale.total)),
                    AmountRow('Modal (HPP)', formatRupiah(sale.totalCost)),
                    AmountRow('Laba kotor', formatRupiah(sale.grossProfit),
                        bold: true,
                        color: sale.grossProfit >= 0
                            ? Colors.green[700]
                            : Colors.red),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: () => _reprint(context, sale),
                  icon: const Icon(Icons.print),
                  label: const Text('Cetak Ulang Struk'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: () {
                    final shop = context.read<ShopBloc>().state;
                    openInvoice(context,
                        shop is ShopLoaded ? shop.shop : const Shop(), sale);
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('Struk Digital (Bagikan)'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _reprint(BuildContext context, Sale sale) async {
    final shop = context.read<ShopBloc>().state;
    if (shop is! ShopLoaded) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await context.read<SaleDetailCubit>().reprint(shop.shop);
    messenger.showSnackBar(SnackBar(
      content: Text(error ?? 'Struk dicetak'),
      backgroundColor: error == null ? Colors.green : Colors.red,
    ));
  }
}
