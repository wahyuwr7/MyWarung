import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/service_locator.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_validators.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../finance/domain/entities/cash_enums.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/restock.dart';
import '../../domain/usecases/restock_usecases.dart';

/// Asks how many units of [product] came in and at what price, then saves
/// the restock. Returns it, or null if cancelled.
Future<Restock?> showRestockSheet(BuildContext context, Product product) {
  return showModalBottomSheet<Restock>(
    context: context,
    isScrollControlled: true,
    builder: (_) => RestockSheet(product: product),
  );
}

/// Where the money for a restock came from. [none] keeps it out of the cash
/// book.
enum _PaidFrom {
  cash('Kas Tunai', CashAccount.cash),
  qris('QRIS/Bank Transfer', CashAccount.qris),
  none('Tidak dicatat', null);

  const _PaidFrom(this.label, this.account);
  final String label;
  final CashAccount? account;
}

class RestockSheet extends StatefulWidget {
  const RestockSheet({super.key, required this.product});

  final Product product;

  @override
  State<RestockSheet> createState() => _RestockSheetState();
}

class _RestockSheetState extends State<RestockSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  late final _unitCost =
      TextEditingController(text: formatThousands(widget.product.costPrice));
  final _note = TextEditingController();
  var _paidFrom = _PaidFrom.cash;
  var _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _quantity.addListener(_refresh);
    _unitCost.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _quantity.dispose();
    _unitCost.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _qty => int.tryParse(_quantity.text.trim()) ?? 0;
  int get _cost => parseRupiah(_unitCost.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final newCost = averageCost(
        stock: product.stock,
        cost: product.costPrice,
        quantity: _qty,
        unitCost: _cost);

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
                const Text('Restok Barang',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(product.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey[700])),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _quantity,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                      labelText: 'Jumlah masuk', suffixText: 'pcs'),
                  validator: AppValidators.positiveWholeNumber,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _unitCost,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    RupiahInputFormatter(),
                  ],
                  decoration: const InputDecoration(
                      labelText: 'Harga modal per pcs', prefixText: 'Rp '),
                  validator: AppValidators.price,
                ),
                const SizedBox(height: 16),
                const Text('Dibayar dari',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                SegmentedButton<_PaidFrom>(
                  showSelectedIcon: false,
                  segments: [
                    for (final p in _PaidFrom.values)
                      ButtonSegment(
                          value: p,
                          label: Text(p.label,
                              textAlign: TextAlign.center, maxLines: 2)),
                  ],
                  selected: {_paidFrom},
                  onSelectionChanged: (s) =>
                      setState(() => _paidFrom = s.first),
                ),
                const SizedBox(height: 6),
                Text(
                  _paidFrom == _PaidFrom.none
                      ? 'Tidak masuk Buku Kas (mis. dibayar uang pribadi '
                          'atau belum dibayar).'
                      : 'Dicatat di Buku Kas sebagai Belanja Stok. Tidak '
                          'mengurangi laba: modal dihitung saat barang terjual.',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _note,
                  decoration: const InputDecoration(
                      labelText: 'Catatan (opsional), mis. nama supplier'),
                ),
                const SizedBox(height: 12),
                InfoCard(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      AmountRow('Total belanja', formatRupiah(_qty * _cost),
                          bold: true),
                      AmountRow('Stok',
                          '${product.stock} → ${product.stock + _qty} pcs'),
                      AmountRow(
                          'Harga modal',
                          newCost == product.costPrice
                              ? formatRupiah(newCost)
                              : '${formatRupiah(product.costPrice)} → '
                                  '${formatRupiah(newCost)}'),
                    ],
                  ),
                ),
                if (_qty > 0 &&
                    product.stock > 0 &&
                    _cost != product.costPrice) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Harga modal baru dirata-rata dengan stok lama.',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: _saving ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Simpan Restok'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await sl<RestockProductUseCase>()(NewRestock(
      productId: widget.product.id,
      quantity: _qty,
      unitCost: _cost,
      account: _paidFrom.account,
      note: _note.text,
    ));
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _saving = false;
        _error = f.message;
      }),
      (restock) => Navigator.pop(context, restock),
    );
  }
}
