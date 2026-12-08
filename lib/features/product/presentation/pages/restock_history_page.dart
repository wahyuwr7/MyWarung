import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/period_selector.dart';
import '../../domain/entities/restock.dart';
import '../cubit/restock_cubits.dart';

/// Riwayat Restok: goods bought in a period.
class RestockHistoryPage extends StatelessWidget {
  const RestockHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Restok'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: BlocBuilder<RestockHistoryCubit, PeriodState<List<Restock>>>(
        builder: (context, state) {
          final restocks = state.data.data;
          return Column(
            children: [
              PeriodSelector(
                range: state.range,
                onChanged: context.read<RestockHistoryCubit>().setRange,
              ),
              if (restocks != null && restocks.isNotEmpty)
                InfoCard(
                  margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Column(
                    children: [
                      AmountRow('${restocks.length} kali restok',
                          '${restocks.fold(0, (s, r) => s + r.quantity)} pcs'),
                      AmountRow(
                          'Total belanja',
                          formatRupiah(
                              restocks.fold(0, (s, r) => s + r.totalCost)),
                          bold: true),
                    ],
                  ),
                ),
              Expanded(
                child: switch (restocks) {
                  null when state.data.status == LoadStatus.failure =>
                    EmptyState(
                        icon: Icons.error_outline, message: state.data.error!),
                  null => const Center(child: CircularProgressIndicator()),
                  [] => const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      message: 'Belum ada restok di periode ini'),
                  _ => ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: restocks.length,
                      itemBuilder: (context, i) =>
                          _RestockTile(restock: restocks[i]),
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

class _RestockTile extends StatelessWidget {
  const _RestockTile({required this.restock});

  final Restock restock;

  @override
  Widget build(BuildContext context) {
    final r = restock;
    final details = [
      '${r.quantity} x ${formatRupiah(r.unitCost)}',
      'Stok ${r.stockBefore} → ${r.stockAfter}',
      r.account?.label ?? 'Tidak dicatat di kas',
    ].join(' • ');
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: Color(0x1A16A34A),
        child: Icon(Icons.add_box_outlined, color: Color(0xFF16A34A)),
      ),
      title: Text(r.productName,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(r.createdAt),
          details,
          if (r.note.isNotEmpty) r.note,
        ].join('\n'),
        style: const TextStyle(fontSize: 12),
      ),
      isThreeLine: true,
      trailing: Text(formatRupiah(r.totalCost),
          style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }
}
