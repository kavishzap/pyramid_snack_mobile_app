import 'dart:io';

import 'package:flutter/material.dart';

import '../../features/order/data/models/order_line_item_model.dart';
import '../../features/order/data/models/order_model.dart';
import 'printer_config.dart';
import 'printer_picker_sheet.dart';
import 'thermal_printer_service.dart';

Future<void> printOrderReceipt(BuildContext context, OrderModel order) async {
  await _printWithPicker(
    context,
    onPrint: () => ThermalPrinterService.instance.printOrder(order),
    successMessage: '${order.orderNumber} sent to printer',
  );
}

/// Always asks which printer to use (for kitchen tickets).
Future<void> printKitchenTicket(BuildContext context, OrderModel order) async {
  await _printWithPicker(
    context,
    onPrint: () => ThermalPrinterService.instance.printKitchenTicket(order),
    successMessage: '${order.orderNumber} sent to kitchen',
    alwaysPickPrinter: true,
    savePrinter: false,
    pickerTitle: 'Select Kitchen Printer',
    pickerSubtitle: 'Choose the kitchen printer for this ticket.',
  );
}

/// Kitchen cancel ticket for items that should no longer be prepared.
Future<void> printKitchenCancelTicket(
  BuildContext context, {
  required OrderModel order,
  required List<OrderLineItemModel> items,
}) async {
  if (items.isEmpty) return;
  await _printWithPicker(
    context,
    onPrint: () => ThermalPrinterService.instance.printKitchenCancelTicket(
      order: order,
      items: items,
    ),
    successMessage: '${order.orderNumber} cancel sent to kitchen',
    alwaysPickPrinter: true,
    savePrinter: false,
    pickerTitle: 'Select Kitchen Printer',
    pickerSubtitle: 'Choose the kitchen printer for this cancel ticket.',
  );
}

Future<bool> printCompiledBillReceipt(
  BuildContext context, {
  required List<OrderModel> orders,
  required String table,
  required String customerName,
  required double total,
  String? billLabel,
}) {
  return _printWithPicker(
    context,
    onPrint: () => ThermalPrinterService.instance.printCompiledBill(
      orders: orders,
      table: table,
      customerName: customerName,
      total: total,
      billLabel: billLabel,
    ),
    successMessage: 'Compiled bill sent to printer',
  );
}

Future<void> openCashDrawer(BuildContext context) async {
  await _printWithPicker(
    context,
    onPrint: () => ThermalPrinterService.instance.openCashDrawer(),
    successMessage: 'Cash drawer opened',
  );
}

Future<void> showPrinterSetup(BuildContext context) async {
  final selected = await showPrinterPickerSheet(context);
  if (selected == null || !context.mounted) return;

  final connected =
      await ThermalPrinterService.instance.connectSavedOr(selected);
  if (!context.mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        connected
            ? 'Connected to ${selected.name}'
            : 'Could not connect to ${selected.name}',
      ),
    ),
  );
}

Future<bool> _printWithPicker(
  BuildContext context, {
  required Future<void> Function() onPrint,
  required String successMessage,
  bool alwaysPickPrinter = false,
  bool savePrinter = true,
  String pickerTitle = 'Select Printer',
  String pickerSubtitle = 'Choose a Bluetooth or USB thermal printer.',
}) async {
  if (!Platform.isAndroid && !Platform.isIOS) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Printing is supported on Android and iOS devices.'),
      ),
    );
    return false;
  }

  final service = ThermalPrinterService.instance;
  SavedPrinter? printer;

  if (!alwaysPickPrinter) {
    printer = await service.loadSavedPrinter();
  }

  if (printer == null) {
    if (!context.mounted) return false;
    printer = await showPrinterPickerSheet(
      context,
      title: pickerTitle,
      subtitle: pickerSubtitle,
    );
    if (printer == null) return false;

    final connected = savePrinter
        ? await service.connectSavedOr(printer)
        : await service.connect(printer);
    if (!connected) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not connect to ${printer.name}')),
      );
      return false;
    }
  } else {
    final connected = await service.connect(printer);
    if (!connected) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not connect to ${printer.name}')),
      );
      return false;
    }
  }

  if (!context.mounted) return false;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );

  try {
    await onPrint();
    if (!context.mounted) return true;
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(successMessage)),
    );
    return true;
  } on ThermalPrinterException catch (e) {
    if (!context.mounted) return false;
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.message)),
    );
    return false;
  } catch (e) {
    if (!context.mounted) return false;
    Navigator.of(context, rootNavigator: true).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not print: $e')),
    );
    return false;
  }
}
