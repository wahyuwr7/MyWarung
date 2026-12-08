import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../domain/entities/customer.dart';
import '../cubit/customer_cubits.dart';

/// Bottom sheet to pick a kasbon customer or add a new one.
/// Needs a [CustomersCubit] above it. Returns the chosen customer.
Future<CustomerBalance?> showCustomerPicker(BuildContext context) {
  final cubit = context.read<CustomersCubit>()..load();
  return showModalBottomSheet<CustomerBalance>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: const _CustomerPickerSheet(),
    ),
  );
}

class _CustomerPickerSheet extends StatefulWidget {
  const _CustomerPickerSheet();

  @override
  State<_CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<_CustomerPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    // Material (not a coloured Container) so list items show tap ripples.
    return Material(
      color: AppTheme.backgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.75,
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2)),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Pilih Pelanggan',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Cari nama pelanggan',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
              ),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primaryColor,
                child: Icon(Icons.person_add, color: Colors.white),
              ),
              title: const Text('Tambah pelanggan baru',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: _addCustomer,
            ),
            const Divider(height: 1),
            Expanded(
              child:
                  BlocBuilder<CustomersCubit, DataState<List<CustomerBalance>>>(
                builder: (context, state) {
                  final all = state.data ?? const <CustomerBalance>[];
                  final list = all
                      .where(
                          (c) => c.customer.name.toLowerCase().contains(_query))
                      .toList();
                  if (state.isLoading && all.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (list.isEmpty) {
                    return Center(
                      child: Text(
                        all.isEmpty
                            ? 'Belum ada pelanggan'
                            : 'Tidak ada yang cocok',
                        style: TextStyle(color: Colors.grey[500]),
                      ),
                    );
                  }
                  return ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final c = list[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              AppTheme.primaryColor.withValues(alpha: 0.1),
                          child: Text(
                            c.customer.name.isEmpty
                                ? '?'
                                : c.customer.name[0].toUpperCase(),
                            style:
                                const TextStyle(color: AppTheme.primaryColor),
                          ),
                        ),
                        title: Text(c.customer.name),
                        subtitle: c.customer.phone.isEmpty
                            ? null
                            : Text(c.customer.phone),
                        trailing: c.outstanding > 0
                            ? Text('Kasbon ${formatRupiah(c.outstanding)}',
                                style: const TextStyle(
                                    color: Colors.orange,
                                    fontWeight: FontWeight.w600))
                            : null,
                        onTap: () => Navigator.of(context).pop(c),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCustomer() async {
    final input = await showNewCustomerDialog(context);
    if (input == null || !mounted) return;
    final result = await context
        .read<CustomersCubit>()
        .addCustomer(name: input.name, phone: input.phone);
    if (!mounted) return;
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(f.message), backgroundColor: Colors.red)),
      (c) => Navigator.of(context).pop(c),
    );
  }
}

/// Asks for a new customer's name and phone.
Future<({String name, String phone})?> showNewCustomerDialog(
    BuildContext context) {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  return showDialog<({String name, String phone})>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Pelanggan Baru'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Masukkan nama' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'No. HP (opsional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal')),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(context)
                  .pop((name: name.text.trim(), phone: phone.text.trim()));
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    ),
  );
}
