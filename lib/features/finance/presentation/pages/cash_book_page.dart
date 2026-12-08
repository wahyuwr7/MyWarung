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
import '../../../../core/widgets/period_selector.dart';
import '../../domain/entities/cash_enums.dart';
import '../../domain/entities/finance.dart';
import '../cubit/finance_cubits.dart';

/// Buku Kas: money in and out with a running balance.
class CashBookPage extends StatelessWidget {
  const CashBookPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CashBookCubit>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buku Kas'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEntry(context),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Catat Kas'),
      ),
      body: BlocBuilder<CashBookCubit, PeriodState<CashBook>>(
        builder: (context, state) {
          final book = state.data.data;
          return Column(
            children: [
              PeriodSelector(range: state.range, onChanged: cubit.setRange),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SegmentedButton<CashAccount?>(
                  segments: [
                    const ButtonSegment(value: null, label: Text('Semua')),
                    for (final a in CashAccount.values)
                      ButtonSegment(value: a, label: Text(a.label)),
                  ],
                  selected: {cubit.account},
                  onSelectionChanged: (s) => cubit.setAccount(s.first),
                ),
              ),
              if (book != null) _Summary(book: book),
              Expanded(
                child: switch (book) {
                  null when state.data.status == LoadStatus.failure =>
                    EmptyState(
                        icon: Icons.error_outline, message: state.data.error!),
                  null => const Center(child: CircularProgressIndicator()),
                  _ when book.lines.isEmpty => const EmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      message: 'Belum ada catatan kas di periode ini'),
                  _ => ListView.builder(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: book.lines.length,
                      // Newest on top; balances were computed oldest first.
                      itemBuilder: (context, i) => _EntryTile(
                          line: book.lines[book.lines.length - 1 - i],
                          showAccount: cubit.account == null),
                    ),
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddEntry(BuildContext context) async {
    final cubit = context.read<CashBookCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final entry = await showModalBottomSheet<NewCashEntry>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddEntrySheet(initialAccount: cubit.account),
    );
    if (entry == null) return;
    final error = await cubit.add(entry);
    messenger.showSnackBar(SnackBar(
      content: Text(error ?? 'Tercatat'),
      backgroundColor: error == null ? Colors.green : Colors.red,
    ));
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.book});

  final CashBook book;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(
        children: [
          AmountRow('Saldo awal', formatRupiah(book.openingBalance)),
          AmountRow('Uang masuk', '+${formatRupiah(book.totalIn)}',
              color: Colors.green[700]),
          AmountRow('Uang keluar', '-${formatRupiah(book.totalOut)}',
              color: Colors.red),
          const Divider(height: 16),
          AmountRow('Saldo akhir', formatRupiah(book.closingBalance),
              bold: true),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.line, required this.showAccount});

  final CashBookLine line;
  final bool showAccount;

  @override
  Widget build(BuildContext context) {
    final e = line.entry;
    final isIn = e.direction == CashDirection.inflow;
    final details = [
      DateFormat('d MMM, HH:mm', 'id_ID').format(e.date),
      if (showAccount) e.account.label,
      if (e.receiptNo != null) e.receiptNo!,
      if (e.customerName != null) e.customerName!,
    ].join(' • ');

    return InfoCard(
      onTap: e.isManual ? () => _confirmDelete(context, e) : null,
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor:
                (isIn ? Colors.green : Colors.red).withValues(alpha: 0.1),
            child: Icon(isIn ? Icons.south_west : Icons.north_east,
                size: 18, color: isIn ? Colors.green[700] : Colors.red),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.category.label,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(details,
                    style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                if (e.note.isNotEmpty && e.saleId == null)
                  Text(e.note,
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIn ? '+' : '-'}${formatRupiah(e.amount)}',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isIn ? Colors.green[700] : Colors.red),
              ),
              Text('Saldo ${formatRupiah(line.balanceAfter)}',
                  style: TextStyle(fontSize: 11, color: Colors.grey[500])),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, CashEntry entry) async {
    final cubit = context.read<CashBookCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: Text(
            '${entry.category.label} ${formatRupiah(entry.amount)} akan dihapus '
            'dari buku kas.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true) return;
    final error = await cubit.delete(entry.id);
    if (error != null) {
      messenger.showSnackBar(
          SnackBar(content: Text(error), backgroundColor: Colors.red));
    }
  }
}

/// Form for an entry added by hand: in/out, account, category, amount,
/// date and note.
class _AddEntrySheet extends StatefulWidget {
  const _AddEntrySheet({this.initialAccount});

  final CashAccount? initialAccount;

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  var _direction = CashDirection.outflow;
  late var _account = widget.initialAccount ?? CashAccount.cash;
  CashCategory? _category;
  var _date = DateTime.now();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categories = CashCategory.manual(_direction);
    if (_category != null && !categories.contains(_category)) _category = null;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppTheme.backgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Catat Kas',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                SegmentedButton<CashDirection>(
                  segments: const [
                    ButtonSegment(
                        value: CashDirection.outflow,
                        label: Text('Uang Keluar')),
                    ButtonSegment(
                        value: CashDirection.inflow, label: Text('Uang Masuk')),
                  ],
                  showSelectedIcon: false,
                  selected: {_direction},
                  onSelectionChanged: (s) =>
                      setState(() => _direction = s.first),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<CashCategory>(
                  key: ValueKey(_direction),
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: [
                    for (final c in categories)
                      DropdownMenuItem(value: c, child: Text(c.label)),
                  ],
                  onChanged: (c) => setState(() => _category = c),
                  validator: (c) => c == null ? 'Pilih kategori' : null,
                ),
                if (_category != null) ...[
                  const SizedBox(height: 6),
                  Text(_categoryHint(_category!),
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    RupiahInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                      labelText: 'Jumlah', prefixText: 'Rp '),
                  validator: AppValidators.positiveAmount,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<CashAccount>(
                  initialValue: _account,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Akun'),
                  items: [
                    for (final a in CashAccount.values)
                      DropdownMenuItem(value: a, child: Text(a.label)),
                  ],
                  onChanged: (a) => setState(() => _account = a!),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                        labelText: 'Tanggal',
                        suffixIcon: Icon(Icons.calendar_today, size: 18)),
                    child: Text(DateFormat('d MMMM yyyy, HH:mm', 'id_ID')
                        .format(_date)),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  decoration:
                      const InputDecoration(labelText: 'Catatan (opsional)'),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: _submit,
                  child: const Text('Simpan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _categoryHint(CashCategory c) => switch (c.reportGroup) {
        CashReportGroup.expense => 'Masuk Laba Rugi sebagai beban.',
        CashReportGroup.otherIncome =>
          'Masuk Laba Rugi sebagai pendapatan lain.',
        _ => switch (c) {
            CashCategory.stockPurchase =>
              'Tidak mengurangi laba sekarang: modal barang dihitung (HPP) '
                  'saat barang terjual.',
            CashCategory.capital =>
              'Uang pemilik masuk ke toko. Bukan pendapatan.',
            CashCategory.ownerWithdrawal =>
              'Uang toko dipakai pribadi. Bukan beban toko.',
            _ => 'Hanya mengubah saldo, tidak masuk Laba Rugi.',
          },
      };

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    final now = DateTime.now();
    // Keep the current time so entries on the same day stay in order.
    setState(() => _date =
        DateTime(picked.year, picked.month, picked.day, now.hour, now.minute));
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(NewCashEntry(
      date: _date,
      account: _account,
      direction: _direction,
      category: _category!,
      amount: parseRupiah(_amount.text)!,
      note: _note.text.trim(),
    ));
  }
}
