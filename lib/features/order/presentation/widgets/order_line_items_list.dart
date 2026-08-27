import 'package:flutter/material.dart';

import '../../data/models/order_line_item_model.dart';
import 'item_price_breakdown.dart';

class OrderLineItemsList extends StatelessWidget {
  const OrderLineItemsList({super.key, required this.items});

  final List<OrderLineItemModel> items;

  @override
  Widget build(BuildContext context) {
    return ItemPriceBreakdown(items: items);
  }
}
