import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/bol_menu_config.dart';
import '../../data/models/cart_bol_selection.dart';
import '../bloc/cart_cubit.dart';
import '../bloc/menu_cubit.dart';
import 'bol_amount_dialog.dart';
import 'bol_picker_sheet.dart';

Future<void> startBolFlow(BuildContext context) async {
  final menuState = context.read<MenuCubit>().state;
  if (!BolMenuConfig.isBolAvailableFor(menuState.period)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('BOL is only available on the Day menu.'),
      ),
    );
    return;
  }

  final amount = await showBolAmountDialog(context);
  if (amount == null || !context.mounted) return;

  final products = BolMenuConfig.sourceProducts(
    categories: menuState.categories,
    products: menuState.products,
  );
  final sourceCategories = menuState.categories
      .where(BolMenuConfig.isSourceCategory)
      .toList();

  if (products.isEmpty) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No dim-sum or boulette items are available.'),
      ),
    );
    return;
  }

  final selections = await showBolPickerSheet(
    context: context,
    maxPieces: amount,
    products: products,
    sourceCategories: sourceCategories,
  );
  if (selections == null || selections.isEmpty || !context.mounted) return;

  final tierProduct = BolMenuConfig.tierProduct(
    categories: menuState.categories,
    products: menuState.products,
    amount: amount,
  );
  final bolSelections = selections
      .map(CartBolSelection.fromBolSelection)
      .toList(growable: false);
  final breakdown = BolMenuConfig.formatCartSelections(bolSelections);
  final price = tierProduct?.productSellingPrice ??
      BolMenuConfig.totalPrice(selections);

  context.read<CartCubit>().addItem(
        CartItem(
          productId: tierProduct?.id ?? 'bol-$amount',
          productName: tierProduct?.productName ?? 'BOL $amount',
          price: price,
          manufacturingPrice: tierProduct?.productManufacturingPrice,
          quantity: 1,
          category: BolMenuConfig.bolCategoryName,
          specialInstructions: breakdown,
          bolSelections: bolSelections,
          isBolBundleItem: true,
        ),
      );

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Added to cart'),
      duration: Duration(seconds: 1),
    ),
  );
}
