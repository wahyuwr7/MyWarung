import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/printer_repository.dart';
import '../../domain/entities/printer_filter.dart';
import 'printer_event.dart';
import 'printer_state.dart';

class PrinterBloc extends Bloc<PrinterEvent, PrinterState> {
  final PrinterRepository repository;

  PrinterBloc({required this.repository}) : super(const PrinterState()) {
    on<InitPrinterEvent>(_onInit);
    on<RefreshPrinterEvent>(_onRefresh);
    on<ScanPrintersEvent>(_onScan);
    on<ConnectPrinterEvent>(_onConnect);
    on<DisconnectPrinterEvent>(_onDisconnect);
    on<TestPrintEvent>(_onTestPrint);
  }

  Future<void> _onInit(
      InitPrinterEvent event, Emitter<PrinterState> emit) async {
    final mac = await repository.getSavedPrinterMac();
    final name = await repository.getSavedPrinterName();
    emit(state.copyWith(
      status: PrinterStatus.initial,
      connectedMac: mac,
      connectedName: name,
    ));
  }

  /// Connects to the saved printer, or else the first paired device that
  /// looks like a printer. Never tries headphones and other devices.
  Future<void> _onRefresh(
      RefreshPrinterEvent event, Emitter<PrinterState> emit) async {
    emit(state.copyWith(status: PrinterStatus.scanning, clearError: true));
    try {
      final devices = await repository.scanDevices();
      final savedMac = await repository.getSavedPrinterMac();
      final candidates = [
        ...devices.where((d) => d.macAdress == savedMac),
        ...devices.where(
            (d) => d.macAdress != savedMac && isLikelyPrinter(d.name)),
      ];
      if (candidates.isEmpty) {
        emit(state.copyWith(
          status: PrinterStatus.scanFailure,
          errorMessage: devices.isEmpty
              ? 'Belum ada perangkat Bluetooth yang dipasangkan.'
              : 'Tidak ada printer di daftar Bluetooth. Pasangkan printer '
                  'dulu, atau pilih manual lewat "Pilih Printer".',
          devices: devices,
        ));
        return;
      }

      for (final device in candidates) {
        emit(state.copyWith(status: PrinterStatus.connecting, devices: devices));
        final success = await repository.connect(device.macAdress);
        if (success) {
          await repository.savePrinterData(device.macAdress, device.name);
          emit(state.copyWith(
            status: PrinterStatus.connected,
            connectedMac: device.macAdress,
            connectedName: device.name,
            devices: devices,
            clearError: true,
          ));
          return;
        }
      }
      emit(state.copyWith(
        status: PrinterStatus.scanFailure,
        errorMessage: 'Gagal terhubung ke printer. Pastikan printer menyala '
            'dan dekat dengan HP.',
        devices: devices,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: PrinterStatus.scanFailure,
        errorMessage: _describe(e),
      ));
    }
  }

  String _describe(Object e) => e.toString().contains('permission')
      ? 'Izin Bluetooth ditolak. Izinkan di pengaturan aplikasi.'
      : e.toString();

  Future<void> _onScan(
      ScanPrintersEvent event, Emitter<PrinterState> emit) async {
    emit(state.copyWith(status: PrinterStatus.scanning, clearError: true));
    try {
      final devices = await repository.scanDevices();
      emit(state.copyWith(
        status: PrinterStatus.scanSuccess,
        devices: devices,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: PrinterStatus.scanFailure,
        errorMessage: _describe(e),
      ));
    }
  }

  Future<void> _onConnect(
      ConnectPrinterEvent event, Emitter<PrinterState> emit) async {
    emit(state.copyWith(status: PrinterStatus.connecting, clearError: true));
    final success = await repository.connect(event.mac);
    if (success) {
      await repository.savePrinterData(event.mac, event.name);
      emit(state.copyWith(
        status: PrinterStatus.connected,
        connectedMac: event.mac,
        connectedName: event.name,
      ));
    } else {
      emit(state.copyWith(
        status: PrinterStatus.connectionFailure,
        errorMessage: 'Gagal terhubung ke ${event.name}',
      ));
    }
  }

  Future<void> _onDisconnect(
      DisconnectPrinterEvent event, Emitter<PrinterState> emit) async {
    await repository.disconnect();
    await repository.clearPrinterData();
    emit(PrinterState(
      status: PrinterStatus.disconnected,
      devices: state.devices,
    ));
  }

  Future<void> _onTestPrint(
      TestPrintEvent event, Emitter<PrinterState> emit) async {
    emit(state.copyWith(status: PrinterStatus.testPrinting));
    await repository.testPrint(event.shopName);
    emit(state.copyWith(status: PrinterStatus.scanSuccess));
  }
}
