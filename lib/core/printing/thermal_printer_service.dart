import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_usb_printer/flutter_usb_printer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/company/data/company_service.dart';
import '../../features/company/data/models/company_model.dart';
import '../../features/order/data/models/order_line_item_model.dart';
import '../../features/order/data/models/order_model.dart';
import 'printer_config.dart';
import 'receipt_builder.dart';

class ThermalPrinterService {
  ThermalPrinterService._();

  static final ThermalPrinterService instance = ThermalPrinterService._();

  static const _prefsKey = 'saved_thermal_printer';

  final FlutterUsbPrinter _usbPrinter = FlutterUsbPrinter();
  final CompanyService _companyService = CompanyService();

  SavedPrinter? _activePrinter;
  CompanyModel? _cachedCompany;

  Future<SavedPrinter?> loadSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return null;

    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return SavedPrinter.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<void> savePrinter(SavedPrinter printer) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(printer.toJson()));
    _activePrinter = printer;
  }

  Future<void> clearSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    _activePrinter = null;
    await _disconnect();
  }

  Future<bool> ensureBluetoothPermissions() async {
    if (!Platform.isAndroid && !Platform.isIOS) return true;

    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();

      return statuses[Permission.bluetoothScan]?.isGranted == true &&
          statuses[Permission.bluetoothConnect]?.isGranted == true;
    }

    return true;
  }

  Future<List<BluetoothInfo>> getBluetoothPrinters() async {
    await ensureBluetoothPermissions();
    if (!await PrintBluetoothThermal.bluetoothEnabled) {
      return [];
    }
    return PrintBluetoothThermal.pairedBluetooths;
  }

  Future<List<Map<String, dynamic>>> getUsbPrinters() async {
    if (!Platform.isAndroid) return [];
    return FlutterUsbPrinter.getUSBDeviceList();
  }

  Future<bool> connect(SavedPrinter printer) async {
    if (printer.type == PrinterConnectionType.bluetooth) {
      return _ensureBluetoothConnected(printer);
    }

    await _disconnect();

    final vendorId = printer.vendorId;
    final productId = printer.productId;
    if (vendorId == null || productId == null) return false;

    final connected = await _usbPrinter.connect(vendorId, productId);
    if (connected == true) {
      _activePrinter = printer;
      await _usbPrinter.setChunkDelay(20);
      return true;
    }
    return false;
  }

  Future<bool> _ensureBluetoothConnected(SavedPrinter printer) async {
    final mac = printer.macAddress;
    if (mac == null || mac.isEmpty) return false;

    final allowed = await ensureBluetoothPermissions();
    if (!allowed) return false;

    final alreadyConnected = await _bluetoothBool(
      () => PrintBluetoothThermal.connectionStatus,
    );
    if (alreadyConnected &&
        _activePrinter?.macAddress == mac &&
        _activePrinter?.type == PrinterConnectionType.bluetooth) {
      return true;
    }

    await _disconnect();

    final connected = await _bluetoothBool(
      () => PrintBluetoothThermal.connect(macPrinterAddress: mac),
    );
    if (!connected) return false;

    _activePrinter = printer;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return true;
  }

  Future<bool> connectSavedOr(SavedPrinter printer) async {
    await savePrinter(printer);
    return connect(printer);
  }

  Future<bool> printBytes(List<int> bytes) async {
    final printer = _activePrinter ?? await loadSavedPrinter();
    if (printer == null) {
      throw const ThermalPrinterException('No printer selected.');
    }

    if (printer.type == PrinterConnectionType.bluetooth) {
      final connected = await _ensureBluetoothConnected(printer);
      if (!connected) {
        throw const ThermalPrinterException('Could not connect to printer.');
      }

      final success = await _writeBluetoothBytes(bytes);
      if (!success) {
        throw const ThermalPrinterException(
          'Print failed. Check that the printer is on and paired.',
        );
      }
      return true;
    }

    if (_activePrinter == null) {
      final connected = await connect(printer);
      if (!connected) {
        throw const ThermalPrinterException('Could not connect to printer.');
      }
    }

    final result = await _usbPrinter.write(Uint8List.fromList(bytes));
    if (result != true) {
      throw const ThermalPrinterException('Print failed.');
    }
    return true;
  }

  Future<CompanyModel?> _loadCompany() async {
    try {
      if (_cachedCompany != null && _hasReceiptDetails(_cachedCompany!)) {
        return _cachedCompany;
      }

      var company = await _companyService.getCachedCompany();
      final missingLogo = company == null ||
          company.companyLogo == null ||
          company.companyLogo!.trim().isEmpty;
      final missingReceiptDetails =
          company == null || !_hasReceiptDetails(company);

      if (missingLogo || missingReceiptDetails) {
        company = await _companyService.syncForCurrentUser();
      }

      return _cachedCompany = company;
    } catch (_) {
      _cachedCompany = null;
      return null;
    }
  }

  bool _hasReceiptDetails(CompanyModel company) {
    try {
      final hasBrn = company.brn != null && company.brn!.trim().isNotEmpty;
      final hasVat = company.vatRate != null;
      return hasBrn || hasVat || company.vatRegistered == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> printOrder(OrderModel order) async {
    final bytes = await _buildReceiptBytes(
      () async {
        final company = await _loadCompany();
        return ReceiptBuilder.buildOrderReceipt(order, company: company);
      },
    );
    await printBytes(bytes);
  }

  Future<void> printKitchenTicket(OrderModel order) async {
    final bytes = await _buildReceiptBytes(
      () => ReceiptBuilder.buildKitchenTicket(order),
    );
    await printBytes(bytes);
  }

  Future<void> printKitchenCancelTicket({
    required OrderModel order,
    required List<OrderLineItemModel> items,
  }) async {
    final bytes = await _buildReceiptBytes(
      () => ReceiptBuilder.buildKitchenCancelTicket(
        order: order,
        items: items,
      ),
    );
    await printBytes(bytes);
  }

  Future<void> printCompiledBill({
    required List<OrderModel> orders,
    required String table,
    required String customerName,
    required double total,
    String? billLabel,
  }) async {
    final bytes = await _buildReceiptBytes(
      () async {
        final company = await _loadCompany();
        return ReceiptBuilder.buildCompiledBillReceipt(
          orders: orders,
          table: table,
          customerName: customerName,
          total: total,
          company: company,
          billLabel: billLabel,
        );
      },
    );
    await printBytes(bytes);
  }

  Future<void> openCashDrawer() async {
    final bytes = await _buildReceiptBytes(ReceiptBuilder.buildOpenDrawer);
    await printBytes(bytes);
  }

  Future<List<int>> _buildReceiptBytes(
    Future<List<int>> Function() build,
  ) async {
    try {
      return await build();
    } on ThermalPrinterException {
      rethrow;
    } catch (e) {
      throw ThermalPrinterException('Could not build receipt: $e');
    }
  }

  Future<bool> _bluetoothBool(Future<bool> Function() action) async {
    try {
      return await action();
    } catch (_) {
      // Native methods typed as bool sometimes complete with null.
      return false;
    }
  }

  Future<bool> _writeBluetoothBytes(List<int> bytes) async {
    const chunkSize = 4096;
    for (var offset = 0; offset < bytes.length; offset += chunkSize) {
      final end = offset + chunkSize > bytes.length
          ? bytes.length
          : offset + chunkSize;
      final chunk = bytes
          .sublist(offset, end)
          .map((value) => value & 0xFF)
          .toList(growable: false);

      try {
        final success = await PrintBluetoothThermal.writeBytes(chunk);
        if (!success) return false;
      } catch (_) {
        // Some Android builds return null instead of true after a successful write.
      }

      if (end < bytes.length) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      }
    }
    return true;
  }

  Future<void> _disconnect() async {
    if (_activePrinter?.type == PrinterConnectionType.bluetooth) {
      try {
        await PrintBluetoothThermal.disconnect;
      } catch (_) {}
    } else if (_activePrinter?.type == PrinterConnectionType.usb) {
      try {
        await _usbPrinter.close();
      } catch (_) {}
    }
    _activePrinter = null;
  }
}

class ThermalPrinterException implements Exception {
  const ThermalPrinterException(this.message);

  final String message;

  @override
  String toString() => message;
}
