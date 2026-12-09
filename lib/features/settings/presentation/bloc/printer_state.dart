import 'package:equatable/equatable.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../domain/entities/printer_filter.dart';

enum PrinterStatus { idle, loading, connecting, disconnecting, testPrinting }

class PrinterState extends Equatable {
  const PrinterState({
    this.status = PrinterStatus.idle,
    this.devices = const [],
    this.selectedMac,
    this.savedMac,
    this.savedName,
    this.connected = false,
    this.message,
    this.messageIsError = false,
  });

  final PrinterStatus status;

  /// Paired Bluetooth devices, printers first.
  final List<BluetoothInfo> devices;

  /// Chosen in the dropdown.
  final String? selectedMac;

  /// The printer receipts go to. Set by connecting, cleared by
  /// disconnecting.
  final String? savedMac;
  final String? savedName;

  /// Whether the Bluetooth link to [savedMac] is up right now.
  final bool connected;

  /// One-off message for a snackbar.
  final String? message;
  final bool messageIsError;

  bool get busy => status != PrinterStatus.idle;

  /// Whether the selected device is the connected printer.
  bool get selectedIsConnected => connected && selectedMac == savedMac;

  List<BluetoothInfo> get printers =>
      devices.where((d) => isLikelyPrinter(d.name)).toList();

  List<BluetoothInfo> get otherDevices =>
      devices.where((d) => !isLikelyPrinter(d.name)).toList();

  PrinterState copyWith({
    PrinterStatus? status,
    List<BluetoothInfo>? devices,
    String? selectedMac,
    String? savedMac,
    String? savedName,
    bool clearSaved = false,
    bool? connected,
    String? message,
    bool messageIsError = false,
  }) {
    return PrinterState(
      status: status ?? this.status,
      devices: devices ?? this.devices,
      selectedMac: selectedMac ?? this.selectedMac,
      savedMac: clearSaved ? null : (savedMac ?? this.savedMac),
      savedName: clearSaved ? null : (savedName ?? this.savedName),
      connected: connected ?? this.connected,
      // Messages are shown once: every new state drops the old one.
      message: message,
      messageIsError: message != null && messageIsError,
    );
  }

  @override
  List<Object?> get props => [
        status,
        devices,
        selectedMac,
        savedMac,
        savedName,
        connected,
        message,
        messageIsError,
      ];
}
