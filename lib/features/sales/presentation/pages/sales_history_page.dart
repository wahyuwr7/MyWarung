import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/period_selector.dart';
import '../../domain/entities/payment_method.dart';
import '../../domain/entities/sale.dart';
import '../cubit/sales_cubits.dart';

/// Riwayat Transaksi: sales for a period.
class SalesHistoryPage extends StatelessWidget {
  const SalesHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocBuilder<SalesHistoryCubit, PeriodState<List<Sale>>>(
        builder: (context, state) {
          final sales = state.data.data;
          return Column(
            children: [
              PeriodSelector(
                range: state.range,
                onChanged: context.read<SalesHistoryCubit>().setRange,
              ),
              if (sales != null) _Totals(sales: sales),
              Expanded(
                child: switch (sales) {
                  null when state.data.status == LoadStatus.failure =>
                    EmptyState(
                        icon: Icons.error_outline, message: state.data.error!),
                  null => const Center(child: CircularProgressIndicator()),
                  [] => const EmptyState(
                      icon: Icons.receipt_long,
                      message: 'Belum ada transaksi di periode ini'),
                  _ => ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: sales.length,
                      itemBuilder: (context, i) => SaleTile(sale: sales[i]),
                    ),
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.sales});

  final List<Sale> sales;

  @override
  Widget build(BuildContext context) {
    final total = sales.fold(0, (sum, s) => sum + s.total);
    final profit = sales.fold(0, (sum, s) => sum + s.grossProfit);
    return InfoCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Row(
        children: [
          _stat('${sales.length} transaksi', formatRupiah(total)),
          _stat('Laba kotor', formatRupiah(profit)),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            Text(value,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

/// One sale in a list. Opens the detail page.
class SaleTile extends StatelessWidget {
  const SaleTile({super.key, required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      onTap: () => context.push('/finance/sales/${sale.id}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sale.receiptNo,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  [
                    DateFormat('d MMM, HH:mm', 'id_ID').format(sale.createdAt),
                    if (sale.customerName != null) sale.customerName!,
                  ].join(' • '),
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatRupiah(sale.total),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              PaymentBadge(method: sale.paymentMethod),
            ],
          ),
        ],
      ),
    );
  }
}

class PaymentBadge extends StatelessWidget {
  const PaymentBadge({super.key, required this.method});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    final color = switch (method) {
      PaymentMethod.cash => Colors.green[700]!,
      PaymentMethod.qris => Colors.blue[700]!,
      PaymentMethod.kasbon => Colors.orange[800]!,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(method.label,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }
}
