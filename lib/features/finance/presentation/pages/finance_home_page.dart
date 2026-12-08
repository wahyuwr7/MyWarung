import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../domain/entities/cash_enums.dart';
import '../../domain/entities/finance.dart';
import '../cubit/finance_cubits.dart';

/// Keuangan: today's numbers, balances and links to the reports.
class FinanceHomePage extends StatelessWidget {
  const FinanceHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FinanceSummaryCubit>();

    // Reports can change the numbers, so refresh when coming back.
    Future<void> open(String route) async {
      await context.push(route);
      cubit.load();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keuangan'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocBuilder<FinanceSummaryCubit, DataState<FinanceSummary>>(
        builder: (context, state) {
          final summary = state.data;
          if (summary == null) {
            return state.status == LoadStatus.failure
                ? EmptyState(icon: Icons.error_outline, message: state.error!)
                : const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _TodayCard(summary: summary),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: CashAccount.cash.label,
                        value: summary.balances[CashAccount.cash] ?? 0,
                        icon: Icons.payments_outlined,
                        margin: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                      ),
                    ),
                    Expanded(
                      child: _StatTile(
                        label: CashAccount.qris.label,
                        value: summary.balances[CashAccount.qris] ?? 0,
                        icon: Icons.qr_code_2,
                        margin: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: 'Kasbon belum lunas',
                        value: summary.kasbonOutstanding,
                        icon: Icons.menu_book_outlined,
                        color: Colors.orange[800],
                        margin: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                        onTap: () => open('/customers'),
                      ),
                    ),
                    Expanded(
                      child: _StatTile(
                        label: 'Laba bersih bulan ini',
                        value: summary.month.netProfit,
                        icon: Icons.trending_up,
                        color: summary.month.netProfit >= 0
                            ? Colors.green[700]
                            : Colors.red,
                        margin: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                        onTap: () => open('/finance/profit-loss'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _MenuTile(
                  icon: Icons.receipt_long,
                  title: 'Riwayat Transaksi',
                  subtitle: 'Semua penjualan dan struk',
                  onTap: () => open('/finance/sales'),
                ),
                _MenuTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Buku Kas',
                  subtitle: 'Uang masuk & keluar, catat pengeluaran',
                  onTap: () => open('/finance/cashbook'),
                ),
                _MenuTile(
                  icon: Icons.assessment_outlined,
                  title: 'Laporan Laba Rugi',
                  subtitle: 'Penjualan, HPP, beban dan laba',
                  onTap: () => open('/finance/profit-loss'),
                ),
                _MenuTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'Riwayat Restok',
                  subtitle: 'Barang masuk dan harga modalnya',
                  onTap: () => open('/products/restocks'),
                ),
                _MenuTile(
                  icon: Icons.people_outline,
                  title: 'Kasbon Pelanggan',
                  subtitle: 'Hutang pelanggan dan pembayarannya',
                  onTap: () => open('/customers'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.summary});

  final FinanceSummary summary;

  @override
  Widget build(BuildContext context) {
    final today = summary.today;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Penjualan hari ini',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 4),
          Text(formatRupiah(today.revenue),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            children: [
              _whiteStat('Transaksi', '${today.salesCount}'),
              _whiteStat('Laba kotor', formatRupiah(today.grossProfit)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _whiteStat(String label, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.margin,
    this.color,
    this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      margin: margin,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color ?? AppTheme.primaryColor, size: 20),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatRupiah(value),
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: color ?? Colors.black87)),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey[500])),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: Colors.grey[300]),
        ],
      ),
    );
  }
}
