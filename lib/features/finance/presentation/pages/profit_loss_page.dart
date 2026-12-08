import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/period_selector.dart';
import '../../../sales/domain/entities/payment_method.dart';
import '../../domain/entities/finance.dart';
import '../cubit/finance_cubits.dart';

/// Laporan Laba Rugi for a period.
class ProfitLossPage extends StatelessWidget {
  const ProfitLossPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laba Rugi'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocBuilder<ProfitLossCubit, PeriodState<ProfitLossReport>>(
        builder: (context, state) {
          final report = state.data.data;
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            children: [
              PeriodSelector(
                range: state.range,
                onChanged: context.read<ProfitLossCubit>().setRange,
              ),
              const SizedBox(height: 8),
              if (report == null)
                state.data.status == LoadStatus.failure
                    ? EmptyState(
                        icon: Icons.error_outline, message: state.data.error!)
                    : const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()))
              else
                ..._report(report),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _report(ProfitLossReport r) {
    final net = r.netProfit;
    return [
      InfoCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(net >= 0 ? 'LABA BERSIH' : 'RUGI BERSIH',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[500],
                    letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(formatRupiah(net),
                style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: net >= 0 ? Colors.green[700] : Colors.red)),
            Text('${r.salesCount} transaksi',
                style: TextStyle(color: Colors.grey[600])),
          ],
        ),
      ),
      InfoCard(
        child: Column(
          children: [
            AmountRow('Penjualan', formatRupiah(r.revenue), bold: true),
            for (final m in PaymentMethod.values)
              if ((r.revenueByMethod[m] ?? 0) > 0)
                AmountRow(m.label, formatRupiah(r.revenueByMethod[m]!),
                    indent: true),
            AmountRow('Harga Pokok Penjualan (HPP)',
                '-${formatRupiah(r.costOfGoodsSold)}'),
            const Divider(height: 16),
            AmountRow('Laba Kotor', formatRupiah(r.grossProfit), bold: true),
          ],
        ),
      ),
      InfoCard(
        child: Column(
          children: [
            AmountRow('Beban Operasional', '-${formatRupiah(r.totalExpenses)}',
                bold: true),
            if (r.expenses.isEmpty)
              const AmountRow('Tidak ada beban', '-', indent: true)
            else
              for (final e in r.expenses.entries)
                AmountRow(e.key.label, formatRupiah(e.value), indent: true),
            AmountRow('Pendapatan Lain', '+${formatRupiah(r.otherIncome)}'),
            const Divider(height: 16),
            AmountRow(
                net >= 0 ? 'Laba Bersih' : 'Rugi Bersih', formatRupiah(net),
                bold: true, color: net >= 0 ? Colors.green[700] : Colors.red),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Text(
          'Penjualan kasbon dihitung saat transaksi terjadi. Belanja stok, '
          'modal masuk, ambil pribadi dan pembayaran kasbon tidak masuk '
          'Laba Rugi; lihat Buku Kas untuk arus uangnya. Laba hanya akurat '
          'jika harga modal produk sudah diisi.',
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
      ),
    ];
  }
}
