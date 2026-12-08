import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_validators.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../../domain/entities/customer.dart';
import '../cubit/customer_cubits.dart';

/// One customer's kasbon: balance, history and taking payments.
class CustomerDetailPage extends StatelessWidget {
  const CustomerDetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CustomerDetailCubit, DataState<CustomerDetail>>(
      builder: (context, state) {
        final detail = state.data;
        final balance = detail?.balance;
        return Scaffold(
          appBar: AppBar(
            title: Text(balance?.customer.name ?? 'Pelanggan'),
            leading: IconButton(
              icon: const Icon(Icons.chevron_left,
                  size: 28, color: AppTheme.primaryColor),
              onPressed: () => context.pop(),
            ),
            actions: [
              if (balance != null)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(context, balance.customer),
                ),
            ],
          ),
          bottomNavigationBar: balance != null && balance.outstanding > 0
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52)),
                      onPressed: () => _pay(context, balance),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('Terima Pembayaran'),
                    ),
                  ),
                )
              : null,
          body: detail == null
              ? (state.status == LoadStatus.failure
                  ? EmptyState(icon: Icons.error_outline, message: state.error!)
                  : const Center(child: CircularProgressIndicator()))
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    InfoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Sisa kasbon',
                              style: TextStyle(color: Colors.grey[600])),
                          Text(formatRupiah(detail.balance.outstanding),
                              style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: detail.balance.outstanding > 0
                                      ? Colors.orange[800]
                                      : Colors.green[700])),
                          const Divider(height: 24),
                          AmountRow('Total kasbon',
                              formatRupiah(detail.balance.totalKasbon)),
                          AmountRow('Sudah dibayar',
                              formatRupiah(detail.balance.totalPaid)),
                          if (detail.balance.customer.phone.isNotEmpty)
                            AmountRow('No. HP', detail.balance.customer.phone),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                      child: Text('RIWAYAT',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[500],
                              letterSpacing: 1)),
                    ),
                    if (detail.history.isEmpty)
                      const EmptyState(
                          icon: Icons.history, message: 'Belum ada kasbon')
                    else
                      for (final h in detail.history) _HistoryTile(entry: h),
                  ],
                ),
        );
      },
    );
  }

  Future<void> _pay(BuildContext context, CustomerBalance balance) async {
    final cubit = context.read<CustomerDetailCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final input = await showDialog<_PaymentInput>(
      context: context,
      builder: (_) => _PaymentDialog(outstanding: balance.outstanding),
    );
    if (input == null) return;
    final error = await cubit.pay(
        amount: input.amount, account: input.account, note: input.note);
    messenger.showSnackBar(SnackBar(
      content: Text(error ?? 'Pembayaran dicatat di Buku Kas'),
      backgroundColor: error == null ? Colors.green : Colors.red,
    ));
  }

  Future<void> _edit(BuildContext context, Customer customer) async {
    final cubit = context.read<CustomerDetailCubit>();
    final name = TextEditingController(text: customer.name);
    final phone = TextEditingController(text: customer.phone);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ubah Pelanggan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nama')),
            const SizedBox(height: 12),
            TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'No. HP')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (saved == true && name.text.trim().isNotEmpty) {
      await cubit.update(
          customer.copyWith(name: name.text.trim(), phone: phone.text.trim()));
    }
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry});

  final KasbonEntry entry;

  @override
  Widget build(BuildContext context) {
    final isSale = entry.type == KasbonEntryType.sale;
    final date = DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(entry.date);
    return InfoCard(
      onTap: isSale && entry.saleId != null
          ? () => context.push('/finance/sales/${entry.saleId}')
          : null,
      child: Row(
        children: [
          Icon(isSale ? Icons.shopping_bag_outlined : Icons.payments_outlined,
              color: isSale ? Colors.orange[800] : Colors.green[700]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    isSale
                        ? 'Kasbon ${entry.receiptNo ?? ''}'
                        : 'Bayar (${entry.account?.label ?? '-'})',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text([date, if (entry.note.isNotEmpty) entry.note].join(' • '),
                    style: TextStyle(fontSize: 12, color: Colors.grey[600])),
              ],
            ),
          ),
          Text(
            '${isSale ? '+' : '-'}${formatRupiah(entry.amount)}',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isSale ? Colors.orange[800] : Colors.green[700]),
          ),
        ],
      ),
    );
  }
}

class _PaymentInput {
  const _PaymentInput(this.amount, this.account, this.note);

  final int amount;
  final CashAccount account;
  final String note;
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.outstanding});

  final int outstanding;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _amount =
      TextEditingController(text: formatThousands(widget.outstanding));
  final _note = TextEditingController();
  var _account = CashAccount.cash;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Terima Pembayaran'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Sisa kasbon ${formatRupiah(widget.outstanding)}',
                style: TextStyle(color: Colors.grey[600])),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                RupiahInputFormatter(),
              ],
              decoration: const InputDecoration(
                  labelText: 'Jumlah bayar', prefixText: 'Rp '),
              validator: (v) {
                final basic = AppValidators.positiveAmount(v);
                if (basic != null) return basic;
                return parseRupiah(v)! > widget.outstanding
                    ? 'Melebihi sisa kasbon'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            SegmentedButton<CashAccount>(
              segments: const [
                ButtonSegment(value: CashAccount.cash, label: Text('Tunai')),
                ButtonSegment(
                    value: CashAccount.qris,
                    label: Text('QRIS/Bank Transfer')),
              ],
              selected: {_account},
              onSelectionChanged: (s) => setState(() => _account = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              decoration:
                  const InputDecoration(labelText: 'Catatan (opsional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal')),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
                context,
                _PaymentInput(
                    parseRupiah(_amount.text)!, _account, _note.text.trim()));
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
