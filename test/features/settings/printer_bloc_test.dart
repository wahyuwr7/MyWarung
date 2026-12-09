import 'package:flutter_test/flutter_test.dart';
import 'package:my_warung/features/sales/domain/entities/sale.dart';
import 'package:my_warung/features/settings/domain/repositories/printer_repository.dart';
import 'package:my_warung/features/settings/presentation/bloc/printer_bloc.dart';
import 'package:my_warung/features/settings/presentation/bloc/printer_event.dart';
import 'package:my_warung/features/settings/presentation/bloc/printer_state.dart';
import 'package:my_warung/features/shop/domain/entities/shop.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class FakePrinterRepository implements PrinterRepository {
  FakePrinterRepository(this.devices);

  final List<BluetoothInfo> devices;
  final connectCalls = <String>[];
  String? savedMac;
  String? savedName;
  String? linkedMac;
  var failConnect = false;

  @override
  bool get isConnected => linkedMac != null;

  @override
  Future<bool> checkConnection() async => isConnected;

  @override
  Future<List<BluetoothInfo>> scanDevices() async => devices;

  @override
  Future<bool> connect(String macAddress) async {
    connectCalls.add(macAddress);
    if (failConnect) return false;
    linkedMac = macAddress;
    return true;
  }

  @override
  Future<bool> disconnect() async {
    linkedMac = null;
    return true;
  }

  @override
  Future<String?> getSavedPrinterMac() async => savedMac;

  @override
  Future<String?> getSavedPrinterName() async => savedName;

  @override
  Future<void> savePrinterData(String mac, String name) async {
    savedMac = mac;
    savedName = name;
  }

  @override
  Future<void> clearPrinterData() async {
    savedMac = null;
    savedName = null;
  }

  @override
  Future<void> testPrint(String shopName) async {}

  @override
  Future<String?> ensureConnected() async => null;

  @override
  Future<String?> printSale(Shop shop, Sale sale) async => null;
}

Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  final buds = BluetoothInfo(name: 'Galaxy Buds2', macAdress: '11');
  final rpp = BluetoothInfo(name: 'RPP02N', macAdress: '22');
  final mpt = BluetoothInfo(name: 'MPT-II', macAdress: '33');

  late FakePrinterRepository repo;
  late PrinterBloc bloc;

  setUp(() {
    repo = FakePrinterRepository([buds, rpp, mpt]);
    bloc = PrinterBloc(repository: repo);
  });

  tearDown(() => bloc.close());

  test('lists printers first and connects to nothing by itself', () async {
    bloc.add(LoadPrintersEvent());
    await settle();

    expect(bloc.state.devices.map((d) => d.name),
        ['MPT-II', 'RPP02N', 'Galaxy Buds2']);
    expect(bloc.state.selectedMac, '33'); // first printer, only selected
    expect(bloc.state.connected, isFalse);
    expect(repo.connectCalls, isEmpty);
  });

  test('connects to the chosen device and remembers it', () async {
    bloc
      ..add(LoadPrintersEvent())
      ..add(const SelectPrinterEvent('22'))
      ..add(ConnectPrinterEvent());
    await settle();

    expect(repo.connectCalls, ['22']);
    expect(bloc.state.connected, isTrue);
    expect(bloc.state.savedName, 'RPP02N');
    expect(repo.savedMac, '22');
    expect(bloc.state.selectedIsConnected, isTrue);
  });

  test('switching printer drops the old link first', () async {
    bloc
      ..add(LoadPrintersEvent())
      ..add(const SelectPrinterEvent('22'))
      ..add(ConnectPrinterEvent());
    await settle();
    bloc
      ..add(const SelectPrinterEvent('33'))
      ..add(ConnectPrinterEvent());
    await settle();

    expect(repo.connectCalls, ['22', '33']);
    expect(repo.linkedMac, '33');
    expect(bloc.state.savedName, 'MPT-II');
  });

  test('disconnect forgets the printer', () async {
    bloc
      ..add(LoadPrintersEvent())
      ..add(const SelectPrinterEvent('22'))
      ..add(ConnectPrinterEvent());
    await settle();
    bloc.add(DisconnectPrinterEvent());
    await settle();

    expect(bloc.state.connected, isFalse);
    expect(bloc.state.savedMac, isNull);
    expect(repo.savedMac, isNull);
    expect(repo.linkedMac, isNull);
  });

  test('a failed connection is reported and nothing is saved', () async {
    repo.failConnect = true;
    final messages = <String>[];
    final sub = bloc.stream
        .where((s) => s.message != null)
        .listen((s) => messages.add(s.message!));
    bloc
      ..add(LoadPrintersEvent())
      ..add(const SelectPrinterEvent('22'))
      ..add(ConnectPrinterEvent());
    await settle();
    await sub.cancel();

    expect(messages.single, startsWith('Gagal terhubung ke RPP02N'));
    expect(bloc.state.status, PrinterStatus.idle);
    expect(repo.savedMac, isNull);
  });

  test('shows the saved printer as not connected after a restart',
      () async {
    repo
      ..savedMac = '22'
      ..savedName = 'RPP02N';
    bloc.add(LoadPrintersEvent());
    await settle();

    expect(bloc.state.selectedMac, '22');
    expect(bloc.state.savedName, 'RPP02N');
    expect(bloc.state.connected, isFalse);
    expect(repo.connectCalls, isEmpty);
  });
}
