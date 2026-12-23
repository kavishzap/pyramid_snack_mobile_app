import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;

import '../../features/company/data/models/company_model.dart';
import '../../features/order/data/models/order_line_item_model.dart';
import '../../features/order/data/models/order_model.dart';
import '../utils/currency_formatter.dart';
import 'receipt_image_loader.dart';

class ReceiptBuilder {
  ReceiptBuilder._();

  static const _codeTable = 'CP1252';
  static const _baseStyle = PosStyles(codeTable: _codeTable);
  static const _centerStyle = PosStyles(
    align: PosAlign.center,
    codeTable: _codeTable,
  );
  static const _centerBoldStyle = PosStyles(
    align: PosAlign.center,
    bold: true,
    codeTable: _codeTable,
  );
  static const _invoiceTitleStyle = PosStyles(
    align: PosAlign.center,
    bold: true,
    height: PosTextSize.size2,
    width: PosTextSize.size2,
    codeTable: _codeTable,
  );

  static CapabilityProfile? _cachedProfile;
  static Future<CapabilityProfile> _profile() async {
    return _cachedProfile ??= await CapabilityProfile.load();
  }

  static Future<Generator> _generator() async {
    final profile = await _profile();
    return Generator(PaperSize.mm80, profile);
  }

  static List<int> _initGenerator(Generator generator) {
    return [
      ...generator.reset(),
      ...generator.setGlobalCodeTable(_codeTable),
    ];
  }

  static Future<List<int>> buildOrderReceipt(
    OrderModel order, {
    CompanyModel? company,
  }) async {
    final generator = await _generator();
    final bytes = <int>[];

    bytes.addAll(_initGenerator(generator));
    bytes.addAll(await _header(
      generator,
      company,
      orderNumbers: [_invoiceNumber(order.orderNumber)],
    ));
    bytes.addAll(_billInfo(
      generator,
      table: order.table,
      name: order.reference,
    ));
    bytes.addAll(generator.hr());
    bytes.addAll(_resetTextStyle(generator));
    bytes.addAll(_orderBlock(
      generator,
      order,
      totalLabel: 'TOTAL',
      company: company,
      showVat: true,
    ));
    bytes.addAll(generator.hr());
    bytes.addAll(_footer(generator));

    return bytes;
  }

  /// Kitchen ticket: order number, time, table/name, items — no prices or logo.
  static Future<List<int>> buildKitchenTicket(OrderModel order) async {
    final generator = await _generator();
    final bytes = <int>[];
    final printedAt = _formatPrintedAt(order.createdAt ?? DateTime.now());

    bytes.addAll(_initGenerator(generator));
    bytes.addAll(generator.text(
      'KITCHEN',
      styles: _centerBoldStyle,
    ));
    bytes.addAll(generator.feed(1));
    bytes.addAll(generator.text(
      _safeText(order.orderNumber),
      styles: _withBase(const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      )),
    ));
    bytes.addAll(generator.feed(1));
    bytes.addAll(generator.text(
      'Time: $printedAt',
      styles: _centerStyle,
    ));

    final table = order.table.trim();
    if (table.isNotEmpty) {
      bytes.addAll(generator.text(
        _safeText('Table: $table'),
        styles: _centerBoldStyle,
      ));
    }

    final name = order.reference.trim();
    if (name.isNotEmpty) {
      bytes.addAll(generator.text(
        _safeText('Guest: $name'),
        styles: _centerStyle,
      ));
    }

    bytes.addAll(generator.hr());
    bytes.addAll(_resetTextStyle(generator));
    bytes.addAll(_kitchenLineItems(generator, order.kitchenItems));

    final notes = order.notes?.trim();
    if (notes != null && notes.isNotEmpty) {
      bytes.addAll(generator.hr());
      bytes.addAll(generator.text(
        'NOTES',
        styles: _withBase(const PosStyles(bold: true)),
      ));
      bytes.addAll(generator.text(
        _safeText(notes),
        styles: _baseStyle,
      ));
    }

    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());

    return bytes;
  }

  /// Kitchen cancel ticket: order number, table/name, cancelled items — no prices.
  static Future<List<int>> buildKitchenCancelTicket({
    required OrderModel order,
    required List<OrderLineItemModel> items,
  }) async {
    final generator = await _generator();
    final bytes = <int>[];
    final printedAt = _formatPrintedAt(DateTime.now());

    bytes.addAll(_initGenerator(generator));
    bytes.addAll(generator.text(
      'CANCEL',
      styles: _invoiceTitleStyle,
    ));
    bytes.addAll(generator.feed(1));
    bytes.addAll(generator.text(
      _safeText(order.orderNumber),
      styles: _withBase(const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
        width: PosTextSize.size2,
      )),
    ));
    bytes.addAll(generator.feed(1));
    bytes.addAll(generator.text(
      'Time: $printedAt',
      styles: _centerStyle,
    ));

    final table = order.table.trim();
    if (table.isNotEmpty) {
      bytes.addAll(generator.text(
        _safeText('Table: $table'),
        styles: _centerBoldStyle,
      ));
    }

    final name = order.reference.trim();
    if (name.isNotEmpty) {
      bytes.addAll(generator.text(
        _safeText('Guest: $name'),
        styles: _centerStyle,
      ));
    }

    bytes.addAll(generator.hr());
    bytes.addAll(generator.text(
      'DO NOT PREPARE',
      styles: _centerBoldStyle,
    ));
    bytes.addAll(generator.hr());
    bytes.addAll(_resetTextStyle(generator));
    bytes.addAll(_kitchenLineItems(generator, items));
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());

    return bytes;
  }

  /// Printed bills use INV-XXXX. The stored order number stays ORD-XXXX.
  static String _invoiceNumber(String orderNumber) {
    final trimmed = orderNumber.trim();
    if (trimmed.toUpperCase().startsWith('ORD')) {
      return 'INV${trimmed.substring(3)}';
    }
    return trimmed;
  }

  /// Keeps Latin-1 characters like è, é, ñ; replaces unsupported Unicode.
  static String _safeText(String value) {
    return value
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2019', "'")
        .replaceAll('\u2018', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2026', '...')
        .replaceAll('\u2022', '*')
        .replaceAll('\u20A8', 'Rs')
        .replaceAll('\u20AC', 'EUR')
        .replaceAll('\u00A3', 'GBP')
        .replaceAll(RegExp(r'[^\u0000-\u00FF]'), '?');
  }

  static PosStyles _withBase(PosStyles styles) {
    return styles.copyWith(codeTable: _codeTable);
  }

  /// ESC/POS pulse for a cash drawer on the printer's RJ11 kick port.
  static Future<List<int>> buildOpenDrawer() async {
    final generator = await _generator();
    return generator.drawer();
  }

  static Future<List<int>> buildCompiledBillReceipt({
    required List<OrderModel> orders,
    required String table,
    required String customerName,
    required double total,
    CompanyModel? company,
    String? billLabel,
  }) async {
    final generator = await _generator();
    final bytes = <int>[];

    bytes.addAll(_initGenerator(generator));
    final splitLabel = billLabel?.trim() ?? '';
    bytes.addAll(await _header(
      generator,
      company,
      title: splitLabel.isEmpty ? 'COMPILE BILL' : splitLabel,
      banner: splitLabel.isEmpty ? 'COMPILE BILL' : 'SPLITTED',
      orderNumbers: [
        for (final order in orders) _invoiceNumber(order.orderNumber),
      ],
    ));
    bytes.addAll(_billInfo(
      generator,
      table: table,
      name: customerName,
    ));
    bytes.addAll(generator.hr());

    for (var index = 0; index < orders.length; index++) {
      bytes.addAll(_resetTextStyle(generator));
      bytes.addAll(_orderBlock(generator, orders[index]));
      if (index < orders.length - 1) {
        bytes.addAll(generator.feed(1));
        bytes.addAll(generator.hr());
      }
    }

    bytes.addAll(generator.hr());
    bytes.addAll(_invoiceTotals(
      generator,
      grandTotal: total,
      company: company,
      fallbackLabel: 'GRAND TOTAL',
    ));
    bytes.addAll(_footer(generator));

    return bytes;
  }

  static List<int> _billInfo(
    Generator generator, {
    required String table,
    required String name,
  }) {
    final printedAt = _formatPrintedAt(DateTime.now());

    return [
      ...generator.row([
        PosColumn(
          text: 'Table: ${_safeText(table)}',
          width: 12,
          styles: _baseStyle,
        ),
      ], multiLine: false),
      ...generator.row([
        PosColumn(
          text: 'Name: ${_safeText(name)}',
          width: 12,
          styles: _baseStyle,
        ),
      ], multiLine: false),
      ...generator.row([
        PosColumn(
          text: 'Date: $printedAt',
          width: 12,
          styles: _baseStyle,
        ),
      ], multiLine: false),
    ];
  }

  static List<int> _orderBlock(
    Generator generator,
    OrderModel order, {
    String totalLabel = 'Order total',
    CompanyModel? company,
    bool showVat = false,
  }) {
    return [
      ...generator.text(
        _safeText(_invoiceNumber(order.orderNumber)),
        styles: _withBase(const PosStyles(bold: true)),
      ),
      ..._lineItems(generator, order.billableItems),
      if (order.discountAmount > 0) ...[
        ..._amountRow(
          generator,
          label: showVat && _showsVat(company) ? 'Items total' : 'Subtotal',
          amount: order.subtotal,
        ),
        ..._amountRow(
          generator,
          label: 'Discount',
          amount: -order.discountAmount,
        ),
      ],
      if (showVat)
        ..._invoiceTotals(
          generator,
          grandTotal: order.orderTotal,
          company: company,
          fallbackLabel: totalLabel,
        )
      else
        ..._amountRow(
          generator,
          label: totalLabel,
          amount: order.orderTotal,
        ),
    ];
  }

  static List<int> _lineItems(
    Generator generator,
    List<OrderLineItemModel> items,
  ) {
    final bytes = <int>[];

    for (final item in items) {
      bytes.addAll(generator.text(
        _safeText(item.productName),
        styles: _withBase(const PosStyles(bold: true)),
      ));
      bytes.addAll(_qtyAmountRow(
        generator,
        label: '${item.quantity} x ${_formatAmount(item.foodUnitPrice)}',
        amount: item.baseTotal,
      ));

      for (final addon in item.addOns) {
        final servings = addon.servingsPerItem;
        final totalQty = addon.totalServings(item.quantity);
        final name = servings > 1
            ? '  + ${addon.displayName} x$servings each'
            : '  + ${addon.displayName}';
        bytes.addAll(generator.text(
          _safeText(name),
          styles: _baseStyle,
        ));
        bytes.addAll(_qtyAmountRow(
          generator,
          label: '  $totalQty x ${_formatAmount(addon.unitPrice)}',
          amount: addon.extraTotal(item.quantity),
        ));
      }

      if (item.specialInstructions.isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText('  Note: ${item.specialInstructions}'),
          styles: _baseStyle,
        ));
      }

      bytes.addAll(generator.feed(1));
    }

    return bytes;
  }

  static List<int> _kitchenLineItems(
    Generator generator,
    List<OrderLineItemModel> items,
  ) {
    final bytes = <int>[];

    for (final item in items) {
      bytes.addAll(generator.text(
        _safeText('${item.quantity} x ${item.productName}'),
        styles: _withBase(const PosStyles(
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size1,
        )),
      ));

      if (item.category.trim().isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText(item.category.trim()),
          styles: _baseStyle,
        ));
      }

      for (final addon in item.addOns) {
        final servings = addon.servingsPerItem;
        final totalQty = addon.totalServings(item.quantity);
        final name = servings > 1
            ? '  + ${addon.displayName} x$totalQty'
            : '  + ${addon.displayName} x$totalQty';
        bytes.addAll(generator.text(
          _safeText(name),
          styles: _baseStyle,
        ));
      }

      if (item.specialInstructions.isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText('  Note: ${item.specialInstructions}'),
          styles: _withBase(const PosStyles(bold: true)),
        ));
      }

      bytes.addAll(generator.feed(1));
    }

    return bytes;
  }

  static List<int> _qtyAmountRow(
    Generator generator, {
    required String label,
    required double amount,
  }) {
    return generator.row([
      PosColumn(
        text: _safeText(label),
        width: 8,
        styles: _baseStyle,
      ),
      PosColumn(
        text: CurrencyFormatter.format(amount),
        width: 4,
        styles: _withBase(const PosStyles(align: PosAlign.right)),
      ),
    ]);
  }

  static String _formatAmount(double value) => value.toStringAsFixed(2);

  /// Menu prices already include VAT. The printed grand total stays the
  /// amount charged; subtotal and VAT are split out of that amount.
  static List<int> _invoiceTotals(
    Generator generator, {
    required double grandTotal,
    required String fallbackLabel,
    CompanyModel? company,
  }) {
    if (!_showsVat(company) || company == null) {
      return _amountRow(
        generator,
        label: fallbackLabel,
        amount: grandTotal,
      );
    }

    final rate = company.vatRate ?? 0;
    var vat = _roundMoney(_vatFromGross(grandTotal, rate));
    var subtotal = _roundMoney(grandTotal - vat);
    final imbalance = _roundMoney(grandTotal - subtotal - vat);
    if (imbalance != 0) {
      subtotal = _roundMoney(subtotal + imbalance);
    }

    return [
      ..._amountRow(generator, label: 'Subtotal', amount: subtotal),
      ..._amountRow(generator, label: _vatRateLabel(rate), amount: vat),
      ..._amountRow(generator, label: 'Grand total', amount: grandTotal),
    ];
  }

  static double _vatFromGross(double gross, double rate) {
    if (rate > 0 && rate <= 1) {
      return gross * rate / (1 + rate);
    }
    return gross * rate / (100 + rate);
  }

  static double _roundMoney(double value) =>
      double.parse(value.toStringAsFixed(2));

  static String _vatRateLabel(double rate) {
    final percent = rate > 0 && rate <= 1 ? rate * 100 : rate;
    final text = percent == percent.roundToDouble()
        ? percent.toStringAsFixed(0)
        : percent.toStringAsFixed(2);
    return 'VAT ($text%)';
  }

  static bool _showsVat(CompanyModel? company) {
    if (company == null) return false;
    try {
      return company.showsVat;
    } catch (_) {
      return false;
    }
  }

  static bool _isVatRegistered(CompanyModel company) {
    try {
      return company.vatRegistered;
    } catch (_) {
      return false;
    }
  }

  static List<int> _amountRow(
    Generator generator, {
    required String label,
    required double amount,
  }) {
    return generator.row([
      PosColumn(
        text: label,
        width: 7,
        styles: _withBase(const PosStyles(bold: true)),
      ),
      PosColumn(
        text: CurrencyFormatter.format(amount),
        width: 5,
        styles: _withBase(const PosStyles(
          align: PosAlign.right,
          bold: true,
        )),
      ),
    ]);
  }

  static Future<List<int>> _header(
    Generator generator,
    CompanyModel? company, {
    String title = 'Order Receipt',
    String? banner,
    List<String> orderNumbers = const [],
  }) async {
    final bytes = <int>[];
    final vatInvoice = _showsVat(company);
    final bannerText = banner?.trim() ?? '';

    if (vatInvoice) {
      bytes.addAll(generator.text(
        'VAT INVOICE',
        styles: _invoiceTitleStyle,
      ));
    }

    if (bannerText.isNotEmpty) {
      bytes.addAll(generator.text(
        _safeText(bannerText),
        styles: _centerBoldStyle,
      ));
    }

    final printedNumbers = <String>{};
    for (final orderNumber in orderNumbers) {
      final trimmed = orderNumber.trim();
      if (trimmed.isEmpty || !printedNumbers.add(trimmed)) continue;
      bytes.addAll(generator.text(
        _safeText(trimmed),
        styles: _centerBoldStyle,
      ));
    }
    if (vatInvoice || bannerText.isNotEmpty || printedNumbers.isNotEmpty) {
      bytes.addAll(generator.feed(1));
    }

    if (company != null) {
      final logoPrinted = await _appendLogo(generator, bytes, company);

      if (!logoPrinted && company.companyUsername.isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText(company.companyUsername),
          styles: _centerBoldStyle,
        ));
      }

      final address = company.address?.trim();
      if (address != null && address.isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText(address),
          styles: _centerStyle,
        ));
      }

      if (logoPrinted && company.companyUsername.isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText(company.companyUsername),
          styles: _centerBoldStyle,
        ));
      }

      final brn = company.brn?.trim();
      if (brn != null && brn.isNotEmpty) {
        bytes.addAll(generator.text(
          _safeText('BRN: $brn'),
          styles: _centerStyle,
        ));
      }

      if (_isVatRegistered(company)) {
        final vatNumber = company.vatNumber?.trim();
        if (vatNumber != null && vatNumber.isNotEmpty) {
          bytes.addAll(generator.text(
            _safeText('VAT No: $vatNumber'),
            styles: _centerStyle,
          ));
        }
      }
    }

    final titleAlreadyShown = bannerText.isNotEmpty && title == bannerText;
    if ((!vatInvoice || title != 'Order Receipt') && !titleAlreadyShown) {
      bytes.addAll(generator.text(
        title,
        styles: _centerStyle,
      ));
    }
    bytes.addAll(generator.hr());

    return bytes;
  }

  static Future<bool> _appendLogo(
    Generator generator,
    List<int> bytes,
    CompanyModel company,
  ) async {
    try {
      final raw = await ReceiptImageLoader.loadBytes(company.companyLogo);
      if (raw == null) return false;

      final img.Image? image = ReceiptImageLoader.prepareForPrint(raw);
      if (image == null) return false;

      bytes.addAll(
        List<int>.from(
          generator.imageRaster(image, align: PosAlign.center),
        ),
      );
      bytes.addAll(generator.feed(1));
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _formatPrintedAt(DateTime dateTime) {
    final local = dateTime.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year.toString();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  static List<int> _resetTextStyle(Generator generator) {
    return generator.setStyles(_withBase(const PosStyles(
      bold: false,
      height: PosTextSize.size1,
      width: PosTextSize.size1,
      align: PosAlign.left,
    )));
  }

  static List<int> _footer(Generator generator) {
    return [
      ...generator.feed(1),
      ...generator.text(
        'Thank you!',
        styles: _centerStyle,
      ),
      ...generator.feed(1),
      ...generator.text(
        'System Powered by Mojhoa Automations Ltd',
        styles: _withBase(const PosStyles(
          align: PosAlign.center,
          fontType: PosFontType.fontB,
        )),
      ),
      ...generator.feed(2),
      ...generator.cut(),
      // Pulse the cash drawer connected to the printer's RJ11 kick port.
      ...generator.drawer(),
    ];
  }
}
