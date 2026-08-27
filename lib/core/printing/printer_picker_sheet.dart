import 'dart:io';

import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import 'printer_config.dart';
import 'thermal_printer_service.dart';

Future<SavedPrinter?> showPrinterPickerSheet(
  BuildContext context, {
  String title = 'Select Printer',
  String subtitle = 'Choose a Bluetooth or USB thermal printer.',
}) {
  return showModalBottomSheet<SavedPrinter>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => PrinterPickerSheet(
      title: title,
      subtitle: subtitle,
    ),
  );
}

class PrinterPickerSheet extends StatefulWidget {
  const PrinterPickerSheet({
    super.key,
    this.title = 'Select Printer',
    this.subtitle = 'Choose a Bluetooth or USB thermal printer.',
  });

  final String title;
  final String subtitle;

  @override
  State<PrinterPickerSheet> createState() => _PrinterPickerSheetState();
}

class _PrinterPickerSheetState extends State<PrinterPickerSheet> {
  final _service = ThermalPrinterService.instance;

  bool _loading = true;
  String? _error;
  List<BluetoothInfo> _bluetoothPrinters = [];
  List<Map<String, dynamic>> _usbPrinters = [];

  @override
  void initState() {
    super.initState();
    _loadPrinters();
  }

  Future<void> _loadPrinters() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final bluetooth = await _service.getBluetoothPrinters();
      final usb = await _service.getUsbPrinters();

      if (!mounted) return;
      setState(() {
        _bluetoothPrinters = bluetooth;
        _usbPrinters = usb;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load printers. Check Bluetooth/USB permissions.';
        _loading = false;
      });
    }
  }

  void _selectBluetooth(BluetoothInfo printer) {
    Navigator.pop(
      context,
      SavedPrinter(
        type: PrinterConnectionType.bluetooth,
        name: printer.name,
        macAddress: printer.macAdress,
      ),
    );
  }

  void _selectUsb(Map<String, dynamic> device) {
    final vendorId = _toInt(device['vendorId']);
    final productId = _toInt(device['productId']);
    if (vendorId == null || productId == null) return;

    final name = device['deviceName']?.toString() ??
        device['productName']?.toString() ??
        'USB Printer';

    Navigator.pop(
      context,
      SavedPrinter(
        type: PrinterConnectionType.usb,
        name: name,
        vendorId: vendorId,
        productId: productId,
      ),
    );
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _loadPrinters,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bluetooth',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (_bluetoothPrinters.isEmpty)
                        Text(
                          'No paired Bluetooth printers found.',
                          style: theme.textTheme.bodyMedium,
                        )
                      else
                        ..._bluetoothPrinters.map(
                          (printer) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.bluetooth_rounded),
                            title: Text(printer.name),
                            subtitle: Text(printer.macAdress),
                            onTap: () => _selectBluetooth(printer),
                          ),
                        ),
                      if (Platform.isAndroid) ...[
                        const SizedBox(height: 20),
                        Text(
                          'USB',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        if (_usbPrinters.isEmpty)
                          Text(
                            'No USB printers detected. Connect the printer with OTG.',
                            style: theme.textTheme.bodyMedium,
                          )
                        else
                          ..._usbPrinters.map(
                            (device) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.usb_rounded),
                              title: Text(
                                device['deviceName']?.toString() ??
                                    device['productName']?.toString() ??
                                    'USB Printer',
                              ),
                              subtitle: Text(
                                'VID ${device['vendorId']} • PID ${device['productId']}',
                              ),
                              onTap: () => _selectUsb(device),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loading ? null : _loadPrinters,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
