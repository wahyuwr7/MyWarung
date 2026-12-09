import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/printer_filter.dart';
import '../../domain/repositories/printer_repository.dart';
import 'printer_event.dart';
import 'printer_state.dart';

/// The printer settings: pick a paired device, connect, disconnect.
/// Never connects to anything the user didn't choose.
class PrinterBloc extends Bloc<PrinterEvent, PrinterState> {
  final PrinterRepository repository;

  PrinterBloc({required this.repository}) : super(const PrinterState()) {
    // One event at a time, in order: a connect must not start while the
    // device list is still loading, or two connects overlap.
    on<InitPrinterEvent>(_onInit, transformer: _sequential);
    on<LoadPrintersEvent>(_onLoad, transformer: _sequential);
    on<SelectPrinterEvent>(_onSelect, transformer: _sequential);
    on<ConnectPrinterEvent>(_onConnect, transformer: _sequential);
    on<DisconnectPrinterEvent>(_onDisconnect, transformer: _sequential);
    on<TestPrintEvent>(_onTestPrint, transformer: _sequential);
  }

  // Handlers of different event types still run side by side; route them
  // all through one queue.
  final _queue = _SerialQueue();

  Stream<E> _sequential<E extends PrinterEvent>(
          Stream<E> events, EventMapper<E> mapper) =>
      events.asyncExpand((e) => _queue.run(() => mapper(e)));

  Future<void> _onInit(
      InitPrinterEvent event, Emitter<PrinterState> emit) async {
    final mac = await repository.getSavedPrinterMac();
    final name = await repository.getSavedPrinterName();
    emit(state.copyWith(
      savedMac: mac,
      savedName: name,
      selectedMac: mac,
      connected: repository.isConnected,
    ));
  }

  Future<void> _onLoad(
      LoadPrintersEvent event, Emitter<PrinterState> emit) async {
    emit(state.copyWith(status: PrinterStatus.loading));
    final savedMac = await repository.getSavedPrinterMac();
    final savedName = await repository.getSavedPrinterName();
    try {
      final devices = await repository.scanDevices();
      final connected = savedMac != null && await repository.checkConnection();
      // Printers first, then everything else, each by name.
      final sorted = [...devices]..sort((a, b) {
          final pa = isLikelyPrinter(a.name), pb = isLikelyPrinter(b.name);
          if (pa != pb) return pa ? -1 : 1;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
      final macs = sorted.map((d) => d.macAdress).toSet();
      final selected = state.selectedMac ?? savedMac;
      emit(state.copyWith(
        status: PrinterStatus.idle,
        devices: sorted,
        savedMac: savedMac,
        savedName: savedName,
        connected: connected,
        selectedMac: macs.contains(selected)
            ? selected
            : sorted
                .where((d) => isLikelyPrinter(d.name))
                .firstOrNull
                ?.macAdress,
        message: sorted.isEmpty
            ? 'Belum ada perangkat Bluetooth yang dipasangkan. Pasangkan '
                'printer di pengaturan Bluetooth HP.'
            : null,
        messageIsError: true,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: PrinterStatus.idle,
        savedMac: savedMac,
        savedName: savedName,
        message: e.toString().contains('permission')
            ? 'Izin Bluetooth ditolak. Izinkan di pengaturan aplikasi.'
            : 'Gagal membaca perangkat Bluetooth: $e',
        messageIsError: true,
      ));
    }
  }

  void _onSelect(SelectPrinterEvent event, Emitter<PrinterState> emit) {
    emit(state.copyWith(selectedMac: event.mac));
  }

  Future<void> _onConnect(
      ConnectPrinterEvent event, Emitter<PrinterState> emit) async {
    final device = state.devices
        .where((d) => d.macAdress == state.selectedMac)
        .firstOrNull;
    if (device == null) return;
    emit(state.copyWith(status: PrinterStatus.connecting));

    // One printer at a time: drop the old link first.
    if (state.connected) await repository.disconnect();

    final success = await repository.connect(device.macAdress);
    if (success) {
      await repository.savePrinterData(device.macAdress, device.name);
      emit(state.copyWith(
        status: PrinterStatus.idle,
        savedMac: device.macAdress,
        savedName: device.name,
        connected: true,
        message: 'Terhubung ke ${device.name}',
      ));
    } else {
      emit(state.copyWith(
        status: PrinterStatus.idle,
        connected: false,
        message: 'Gagal terhubung ke ${device.name}. Pastikan printer '
            'menyala dan dekat dengan HP.',
        messageIsError: true,
      ));
    }
  }

  Future<void> _onDisconnect(
      DisconnectPrinterEvent event, Emitter<PrinterState> emit) async {
    final name = state.savedName;
    emit(state.copyWith(status: PrinterStatus.disconnecting));
    await repository.disconnect();
    await repository.clearPrinterData();
    emit(state.copyWith(
      status: PrinterStatus.idle,
      clearSaved: true,
      connected: false,
      message: name == null ? 'Printer diputus' : '$name diputus',
    ));
  }

  Future<void> _onTestPrint(
      TestPrintEvent event, Emitter<PrinterState> emit) async {
    emit(state.copyWith(status: PrinterStatus.testPrinting));
    final error = await repository.ensureConnected();
    if (error == null) await repository.testPrint(event.shopName);
    emit(state.copyWith(
      status: PrinterStatus.idle,
      connected: repository.isConnected,
      message: error ?? 'Tes cetak dikirim',
      messageIsError: error != null,
    ));
  }
}

/// Runs streams one after another across all event types.
class _SerialQueue {
  Future<void> _tail = Future.value();

  Stream<T> run<T>(Stream<T> Function() body) {
    final controller = StreamController<T>();
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    previous.then((_) async {
      try {
        await controller.addStream(body());
      } finally {
        done.complete();
        await controller.close();
      }
    });
    return controller.stream;
  }
}
