import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/printer_filter.dart';
import '../bloc/printer_bloc.dart';
import '../bloc/printer_event.dart';
import '../bloc/printer_state.dart';

/// Pick a paired Bluetooth printer from a dropdown, then connect or
/// disconnect it.
class PrinterSettingsCard extends StatelessWidget {
  const PrinterSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PrinterBloc, PrinterState>(
      listenWhen: (prev, curr) => curr.message != null,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(state.message!),
          backgroundColor: state.messageIsError ? Colors.red : Colors.green,
        ));
      },
      builder: (context, state) {
        final bloc = context.read<PrinterBloc>();
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[100]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Status(state: state),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _DeviceDropdown(state: state)),
                  const SizedBox(width: 4),
                  if (state.status == PrinterStatus.loading)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  else
                    IconButton(
                      tooltip: 'Muat ulang daftar',
                      icon: const Icon(Icons.refresh),
                      color: AppTheme.primaryColor,
                      onPressed: () => bloc.add(LoadPrintersEvent()),
                    ),
                  IconButton(
                    tooltip: 'Pengaturan Bluetooth',
                    icon: const Icon(Icons.bluetooth),
                    color: Colors.grey,
                    onPressed: () => AppSettings.openAppSettings(
                        type: AppSettingsType.bluetooth),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Actions(state: state),
              const SizedBox(height: 12),
              Text(
                'Printer belum ada di daftar? Nyalakan printer, pasangkan '
                'lewat tombol Bluetooth di atas, lalu muat ulang.',
                style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: Colors.grey[500]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.state});

  final PrinterState state;

  @override
  Widget build(BuildContext context) {
    final (String label, MaterialColor color) = switch (state) {
      PrinterState(status: PrinterStatus.connecting) => (
          'MENGHUBUNGKAN...',
          Colors.orange
        ),
      PrinterState(connected: true) => ('TERHUBUNG', Colors.teal),
      PrinterState(savedMac: != null) => ('TIDAK TERHUBUNG', Colors.grey),
      _ => ('BELUM DIPILIH', Colors.grey),
    };
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child:
              const Icon(Icons.print, color: AppTheme.primaryColor, size: 20),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Printer Struk',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 2),
              Text(
                state.savedName ?? 'Belum ada printer',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 9, fontWeight: FontWeight.bold, color: color[800])),
        ),
      ],
    );
  }
}

class _DeviceDropdown extends StatelessWidget {
  const _DeviceDropdown({required this.state});

  final PrinterState state;

  DropdownMenuItem<String> _item(BluetoothInfo d) {
    final printer = isLikelyPrinter(d.name);
    return DropdownMenuItem(
      value: d.macAdress,
      child: Row(
        children: [
          Icon(printer ? Icons.print : Icons.bluetooth,
              size: 18, color: printer ? AppTheme.primaryColor : Colors.grey),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              d.name.isEmpty ? d.macAdress : d.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: printer ? null : Colors.grey[700]),
            ),
          ),
          if (d.macAdress == state.savedMac && state.connected)
            Icon(Icons.check_circle, size: 16, color: Colors.teal[600]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final printers = state.printers;
    final others = state.otherDevices;
    final items = [
      ...printers.map(_item),
      if (others.isNotEmpty)
        // Divider between printers and other devices; not selectable.
        DropdownMenuItem<String>(
          enabled: false,
          value: '__others__',
          child: Text(
            printers.isEmpty
                ? 'Tidak ada printer. Perangkat lain:'
                : 'Perangkat lain',
            style: TextStyle(fontSize: 12, color: Colors.grey[500]),
          ),
        ),
      ...others.map(_item),
    ];
    final selected = state.devices.any((d) => d.macAdress == state.selectedMac)
        ? state.selectedMac
        : null;

    return DropdownButtonFormField<String>(
      key: ValueKey(
          Object.hashAll([...state.devices.map((d) => d.macAdress), selected])),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Pilih perangkat',
        hintText: state.devices.isEmpty
            ? 'Belum ada perangkat dipasangkan'
            : 'Pilih printer',
        isDense: true,
      ),
      items: items,
      onChanged: state.busy
          ? null
          : (mac) {
              if (mac != null) {
                context.read<PrinterBloc>().add(SelectPrinterEvent(mac));
              }
            },
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state});

  final PrinterState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<PrinterBloc>();
    final canConnect = !state.busy &&
        state.selectedMac != null &&
        state.devices.any((d) => d.macAdress == state.selectedMac) &&
        !state.selectedIsConnected;
    final canDisconnect = !state.busy && state.savedMac != null;

    Widget spinner() => const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44)),
                onPressed:
                    canConnect ? () => bloc.add(ConnectPrinterEvent()) : null,
                icon: state.status == PrinterStatus.connecting
                    ? spinner()
                    : const Icon(Icons.link),
                label: Text(state.connected && !state.selectedIsConnected
                    ? 'Ganti Printer'
                    : 'Hubungkan'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    foregroundColor: Colors.red),
                onPressed: canDisconnect
                    ? () => bloc.add(DisconnectPrinterEvent())
                    : null,
                icon: state.status == PrinterStatus.disconnecting
                    ? spinner()
                    : const Icon(Icons.link_off),
                label: const Text('Putuskan'),
              ),
            ),
          ],
        ),
        if (state.savedMac != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: state.busy
                ? null
                : () {
                    final shop = context.read<ShopBloc>().state;
                    bloc.add(TestPrintEvent(
                        shop is ShopLoaded ? shop.shop.name : 'MyWarung'));
                  },
            icon: state.status == PrinterStatus.testPrinting
                ? spinner()
                : const Icon(Icons.receipt_long),
            label: const Text('Tes Cetak'),
          ),
        ],
      ],
    );
  }
}
