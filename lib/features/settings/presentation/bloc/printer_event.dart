import 'package:equatable/equatable.dart';

abstract class PrinterEvent extends Equatable {
  const PrinterEvent();

  @override
  List<Object?> get props => [];
}

/// Reads the saved printer. Cheap: no Bluetooth calls, run at app start.
class InitPrinterEvent extends PrinterEvent {}

/// Lists the paired Bluetooth devices and checks the connection. Asks for
/// Bluetooth permission if needed. Run when the settings page opens.
class LoadPrintersEvent extends PrinterEvent {}

/// The user picked a device in the list (not connected yet).
class SelectPrinterEvent extends PrinterEvent {
  final String mac;

  const SelectPrinterEvent(this.mac);

  @override
  List<Object?> get props => [mac];
}

/// Connects to the selected device and remembers it for printing.
class ConnectPrinterEvent extends PrinterEvent {}

/// Disconnects and forgets the printer, so nothing reconnects to it.
class DisconnectPrinterEvent extends PrinterEvent {}

class TestPrintEvent extends PrinterEvent {
  final String shopName;

  const TestPrintEvent(this.shopName);

  @override
  List<Object?> get props => [shopName];
}
