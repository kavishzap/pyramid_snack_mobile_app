import 'package:equatable/equatable.dart';

import '../bol_menu_config.dart' show BolSelection;

class CartBolSelection extends Equatable {
  const CartBolSelection({
    required this.productId,
    required this.productName,
    required this.price,
    required this.quantity,
    this.manufacturingPrice,
  });

  final String productId;
  final String productName;
  final double price;
  final int quantity;
  final double? manufacturingPrice;

  double get lineTotal => price * quantity;

  factory CartBolSelection.fromBolSelection(BolSelection selection) {
    return CartBolSelection(
      productId: selection.product.id,
      productName: selection.product.productName,
      price: selection.product.productSellingPrice,
      quantity: selection.quantity,
      manufacturingPrice: selection.product.productManufacturingPrice,
    );
  }

  @override
  List<Object?> get props => [
        productId,
        productName,
        price,
        quantity,
        manufacturingPrice,
      ];
}
