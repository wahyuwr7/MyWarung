import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/printer_filter.dart';
import '../bloc/printer_bloc.dart';
import '../bloc/printer_event.dart';
import '../bloc/printer_state.dart';

/// Lists paired Bluetooth printers to connect to. Other devices (headphones,
/// watches) are hidden unless "show all" is switched on.
Future<void> showPrinterPicker(BuildContext context) {
  final bloc = context.read<PrinterBloc>()..add(ScanPrintersEvent());
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => BlocProvider.value(
      value: bloc,
      child: const PrinterPickerSheet(),
    ),
  );
}

class PrinterPickerSheet extends StatefulWidget {
  const PrinterPickerSheet({super.key});

  @override
  State<PrinterPickerSheet> createState() => _PrinterPickerSheetState();
}

class _PrinterPickerSheetState extends State<PrinterPickerSheet> {
  var _showAll = false;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.backgroundColor,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: BlocBuilder<PrinterBloc, PrinterState>(
          builder: (context, state) {
            final printers = state.devices
                .where((d) => _showAll || isLikelyPrinter(d.name))
                .toList();
            final hidden = state.devices.length - printers.length;
            final busy = state.status == PrinterStatus.scanning ||
                state.status == PrinterStatus.connecting;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 0),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('Pilih Printer',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                      if (busy)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                              width: 20,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2)),
                        )
                      else
                        IconButton(
                          tooltip: 'Muat ulang',
                          icon: const Icon(Icons.refresh,
                              color: AppTheme.primaryColor),
                          onPressed: () => context
                              .read<PrinterBloc>()
                              .add(ScanPrintersEvent()),
                        ),
                    ],
                  ),
                ),
                SwitchListTile(
                  dense: true,
                  title: const Text('Tampilkan semua perangkat'),
                  subtitle: Text(_showAll
                      ? 'Semua perangkat Bluetooth yang dipasangkan'
                      : hidden > 0
                          ? '$hidden perangkat non-printer disembunyikan'
                          : 'Hanya perangkat yang terlihat seperti printer'),
                  value: _showAll,
                  onChanged: (v) => setState(() => _showAll = v),
                ),
                const Divider(height: 1),
                Flexible(
                  child: printers.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            state.status == PrinterStatus.scanning
                                ? 'Mencari perangkat...'
                                : 'Printer tidak ditemukan. Nyalakan printer '
                                    'dan pasangkan dulu di pengaturan '
                                    'Bluetooth HP, lalu muat ulang.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        )
                      : ListView(
                          shrinkWrap: true,
                          children: [
                            for (final d in printers)
                              ListTile(
                                leading: Icon(
                                  isLikelyPrinter(d.name)
                                      ? Icons.print
                                      : Icons.bluetooth,
                                  color: AppTheme.primaryColor,
                                ),
                                title: Text(d.name.isEmpty ? '(tanpa nama)' : d.name),
                                subtitle: Text(d.macAdress),
                                trailing: d.macAdress == state.connectedMac
                                    ? Icon(Icons.check_circle,
                                        color: Colors.teal[600])
                                    : null,
                                enabled: !busy,
                                onTap: () {
                                  context.read<PrinterBloc>().add(
                                      ConnectPrinterEvent(
                                          mac: d.macAdress, name: d.name));
                                  Navigator.pop(context);
                                },
                              ),
                          ],
                        ),
                ),
                SizedBox(height: MediaQuery.of(context).padding.bottom + 12),
              ],
            );
          },
        ),
      ),
    );
  }
}
