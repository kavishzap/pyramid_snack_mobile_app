import '../../menu/data/bol_menu_config.dart';
import '../../menu/presentation/bloc/cart_cubit.dart';

class PostOrderLine {
  const PostOrderLine({
    required this.menuItemId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.addOns = const [],
  });

  final String? menuItemId;
  final String name;
  final int quantity;
  final double unitPrice;
  final List<CartAddOnRef> addOns;

  double get addOnsPerUnit => addOns.fold(
        0.0,
        (sum, addon) => sum + addon.price * addon.quantity,
      );

  /// Food price plus its add-ons, for the quantity on this line.
  double get lineTotal => (unitPrice + addOnsPerUnit) * quantity;
}

class CartAddOnRef {
  const CartAddOnRef({
    required this.productId,
    required this.name,
    required this.price,
    required this.quantity,
  });

  final String? productId;
  final String name;
  final double price;
  final int quantity;
}

List<PostOrderLine> expandCartItemsForPosting(List<CartItem> items) {
  final lines = <PostOrderLine>[];

  for (final item in items) {
    if (_isBolCartItem(item)) {
      lines.addAll(_expandBolItem(item));
      continue;
    }

    lines.add(
      PostOrderLine(
        menuItemId: _validUuid(item.productId),
        name: item.productName,
        quantity: item.quantity,
        unitPrice: item.price,
        addOns: item.addOns
            .map(
              (addon) => CartAddOnRef(
                productId: _validUuid(addon.productId),
                name: addon.name,
                price: addon.price,
                quantity: addon.quantity,
              ),
            )
            .toList(),
      ),
    );
  }

  return lines;
}

List<String> bolSummariesForNotes(List<CartItem> items) {
  return items
      .where(_isBolCartItem)
      .map(
        (item) =>
            '${item.productName}: ${BolMenuConfig.formatCartSelections(item.bolSelectionLines)}',
      )
      .toList();
}

bool _isBolCartItem(CartItem item) {
  return item.isBolBundleItem ||
      item.bolSelectionLines.isNotEmpty ||
      BolMenuConfig.isBolCategoryName(item.category) ||
      item.productId.startsWith('bol-');
}

List<PostOrderLine> _expandBolItem(CartItem item) {
  final bundleQty = item.quantity;
  final expanded = item.bolSelectionLines
      .where((selection) => selection.quantity > 0)
      .map(
        (selection) => PostOrderLine(
          menuItemId: _validUuid(selection.productId),
          name: selection.productName,
          quantity: selection.quantity * bundleQty,
          unitPrice: selection.price,
        ),
      )
      .toList();

  if (expanded.isEmpty) {
    throw StateError(
      'BOL "${item.productName}" is missing item details. Remove it and add BOL again.',
    );
  }

  final pieceTotal = expanded.fold(0.0, (sum, line) => sum + line.lineTotal);
  final targetTotal = item.lineTotal;

  if (pieceTotal > 0 && (pieceTotal - targetTotal).abs() > 0.009) {
    final ratio = targetTotal / pieceTotal;
    return expanded
        .map(
          (line) => PostOrderLine(
            menuItemId: line.menuItemId,
            name: line.name,
            quantity: line.quantity,
            unitPrice: line.unitPrice * ratio,
          ),
        )
        .toList();
  }

  return expanded;
}

String? _validUuid(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final uuid = RegExp(
    r'^[0-9a-fA-F]{8}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{12}$',
  );
  if (!uuid.hasMatch(trimmed)) return null;
  return trimmed;
}
