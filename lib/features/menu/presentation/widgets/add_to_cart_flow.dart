import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';

import '../../data/models/cart_addon_model.dart';
import '../../data/models/product_model.dart';
import '../bloc/cart_cubit.dart';
import '../bloc/menu_cubit.dart';
import 'addon_picker_sheet.dart';

/// Returns `null` when user wants add-ons, `[]` when they decline.
Future<List<CartAddOn>?> showAddOnPromptDialog(BuildContext context) {
  return showDialog<List<CartAddOn>?>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Add Add-ons?'),
        content: const Text('Would you like to add add-ons to this item?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, <CartAddOn>[]),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, null),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
            ),
            child: const Text('Yes'),
          ),
        ],
      );
    },
  );
}

Future<void> handleAddToCartFlow({
  required BuildContext context,
  required ProductModel product,
  required int quantity,
  required String specialInstructions,
}) async {
  final menuCubit = context.read<MenuCubit>();
  final cartCubit = context.read<CartCubit>();

  var addOns = <CartAddOn>[];
  if (product.allowAddOn) {
    final wantsAddOns = await showAddOnPromptDialog(context);
    if (!context.mounted) return;

    if (wantsAddOns == null) {
      addOns = await showAddOnPickerSheet(
        context: context,
        addOnProducts: menuCubit.addOnProductsFor(product),
        categoryName: menuCubit.addOnCategoryLabel,
        parentCategoryName: product.productCategory,
      );
      if (!context.mounted) return;
    }
  }

  cartCubit.addItem(
    CartItem(
      productId: product.id,
      productName: product.productName,
      price: product.productSellingPrice,
      manufacturingPrice: product.productManufacturingPrice,
      quantity: quantity,
      category: product.productCategory ?? 'Uncategorized',
      specialInstructions: specialInstructions,
      image: product.productImage,
      addOns: addOns,
    ),
  );

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Added to cart'),
      duration: Duration(seconds: 1),
    ),
  );
}
