import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/presentation/load_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/info_card.dart';
import '../../domain/entities/customer.dart';
import '../cubit/customer_cubits.dart';
import '../widgets/customer_picker_sheet.dart';

/// Kasbon Pelanggan: who owes what.
class CustomersPage extends StatelessWidget {
  const CustomersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CustomersCubit>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasbon Pelanggan'),
        leading: IconButton(
          icon: const Icon(Icons.chevron_left,
              size: 28, color: AppTheme.primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text('Pelanggan'),
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          final input = await showNewCustomerDialog(context);
          if (input == null) return;
          final result =
              await cubit.addCustomer(name: input.name, phone: input.phone);
          result.fold(
              (f) => messenger.showSnackBar(SnackBar(
                  content: Text(f.message), backgroundColor: Colors.red)),
              (_) {});
        },
      ),
      body: BlocBuilder<CustomersCubit, DataState<List<CustomerBalance>>>(
        builder: (context, state) {
          final list = state.data;
          if (list == null) {
            return state.status == LoadStatus.failure
                ? EmptyState(icon: Icons.error_outline, message: state.error!)
                : const Center(child: CircularProgressIndicator());
          }
          if (list.isEmpty) {
            return const EmptyState(
                icon: Icons.people_outline,
                message: 'Belum ada pelanggan.\nPelanggan bisa ditambahkan di '
                    'sini atau saat memilih Kasbon di pembayaran.');
          }
          final totalOwed = list.fold(0, (sum, c) => sum + c.outstanding);
          final owing = list.where((c) => c.outstanding > 0).length;
          return RefreshIndicator(
            onRefresh: cubit.load,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                InfoCard(
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total kasbon belum lunas',
                          style: TextStyle(color: Colors.grey[600])),
                      Text(formatRupiah(totalOwed),
                          style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange[800])),
                      Text('$owing dari ${list.length} pelanggan',
                          style: TextStyle(color: Colors.grey[600])),
                    ],
                  ),
                ),
                for (final c in list)
                  InfoCard(
                    onTap: () async {
                      await context.push('/customers/${c.customer.id}');
                      cubit.load();
                    },
                    child: Row(
                      children: [
                        CircleAvatar(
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
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.customer.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              if (c.customer.phone.isNotEmpty)
                                Text(c.customer.phone,
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[600])),
                            ],
                          ),
                        ),
                        c.outstanding > 0
                            ? Text(formatRupiah(c.outstanding),
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange[800]))
                            : Text('Lunas',
                                style: TextStyle(
                                    color: Colors.green[700],
                                    fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
