import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app.dart';
import '../../../../core/printing/print_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/mpin_input.dart';
import '../../../menu/presentation/bloc/cart_cubit.dart';
import '../../../menu/presentation/widgets/order_confirmed_dialog.dart';
import '../../data/models/order_line_item_model.dart';
import '../../data/models/order_model.dart';
import '../bloc/orders_cubit.dart';

class ModifyOrderPage extends StatefulWidget {
  const ModifyOrderPage({super.key, required this.orderId});

  final String orderId;

  @override
  State<ModifyOrderPage> createState() => _ModifyOrderPageState();
}

class _ModifyOrderPageState extends State<ModifyOrderPage> {
  OrderModel? _order;
  bool _loading = true;
  String? _error;
  String? _busyLineId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final order =
          await context.read<OrdersCubit>().repository.getOrderById(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = order;
        _loading = false;
        _busyLineId = null;
        _error = order == null ? 'Order not found.' : null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _busyLineId = null;
        _error = error.toString();
      });
    }
  }

  Future<bool> _run(String? lineId, Future<void> Function() action) async {
    setState(() => _busyLineId = lineId ?? 'order');
    try {
      await action();
      await _load();
      return true;
    } catch (error) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_modifyError(error))),
      );
      setState(() => _busyLineId = null);
      return false;
    }
  }

  Future<bool> _askSendToKitchen({
    required String title,
    required String message,
  }) async {
    final order = _order;
    if (order == null || !mounted) return false;
    return showOrderConfirmedDialog(
      context: context,
      orderNumber: order.orderNumber,
      title: title,
      message: message,
    );
  }

  Future<void> _printKitchenCancel(List<OrderLineItemModel> items) async {
    final order = _order;
    if (order == null || items.isEmpty || !mounted) return;
    final sendToKitchen = await _askSendToKitchen(
      title: 'Item Removed',
      message: 'Send a cancel ticket to the kitchen?',
    );
    if (!sendToKitchen || !mounted) return;
    await printKitchenCancelTicket(
      context,
      order: order,
      items: items,
    );
  }

  Future<void> _printKitchenAdd(List<OrderLineItemModel> items) async {
    final order = _order;
    if (order == null || items.isEmpty || !mounted) return;
    final sendToKitchen = await _askSendToKitchen(
      title: 'Items Added',
      message: 'Send the new items to the kitchen?',
    );
    if (!sendToKitchen || !mounted) return;
    await printKitchenTicket(
      context,
      OrderModel(
        id: order.id,
        orderNumber: order.orderNumber,
        orderDate: order.orderDate,
        createdAt: DateTime.now(),
        table: order.table,
        reference: order.reference,
        orderTotal: order.orderTotal,
        statusValue: order.statusValue,
        items: items,
      ),
    );
  }

  String _modifyError(Object error) {
    if (error is StateError) return error.message;
    final text = error.toString().toLowerCase();
    if (text.contains('status') &&
        (text.contains('schema cache') || text.contains('column'))) {
      return 'Run db/migrations/add_order_modification.sql in the Supabase SQL editor, then try again.';
    }
    return error.toString();
  }

  Future<bool> _confirmMpin(String reason) async {
    final userId = context.authService.userId;
    final mpinService = context.mpinService;
    if (userId == null) return false;
    final controller = TextEditingController();
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Manager approval'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(reason),
              const SizedBox(height: 12),
              MpinInput(controller: controller, autofocus: true),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
    final mpin = controller.text;
    controller.dispose();
    if (approved != true) return false;
    return mpinService.verifyMpin(userId, mpin);
  }

  Future<void> _changeQuantity(OrderLineItemModel item, int quantity) async {
    if (quantity < 1) {
      await _cancelItem(item);
      return;
    }
    final previousQuantity = item.quantity;
    final saved = await _run(item.id, () {
      return context.read<OrdersCubit>().repository.updateLineQuantity(
            orderId: widget.orderId,
            lineId: item.id,
            quantity: quantity,
          );
    });
    if (!saved || !item.isSent || quantity == previousQuantity) return;
    if (quantity < previousQuantity) {
      await _printKitchenCancel([
        item.forSplitQuantity(previousQuantity - quantity, 0),
      ]);
      return;
    }
    await _printKitchenAdd([
      item.forSplitQuantity(quantity - previousQuantity, 0),
    ]);
  }

  Future<void> _cancelItem(OrderLineItemModel item) async {
    if (item.isServed) {
      final choice = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Served item'),
            content: Text(
              '${item.productName} is already served. Keep the charge, or void it off the bill?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Back'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'keep'),
                child: const Text('Keep charge'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, 'void'),
                child: const Text('Void'),
              ),
            ],
          );
        },
      );
      if (choice != 'void' || !mounted) return;
      final approved = await _confirmMpin(
        'Enter the staff MPIN to void ${item.productName}.',
      );
      if (!approved || !mounted) return;
    } else {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Remove item?'),
            content: Text(
              'Remove ${item.productName} from ${(_order?.orderNumber) ?? 'this order'}? It has not been served.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Keep'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Remove'),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !mounted) return;
    }

    final notifyKitchen = item.isSent;
    final saved = await _run(item.id, () {
      return context.read<OrdersCubit>().repository.cancelLine(
            orderId: widget.orderId,
            lineId: item.id,
          );
    });
    if (saved && notifyKitchen) {
      await _printKitchenCancel([item]);
    }
  }

  void _addItems(OrderModel order) {
    context.read<CartCubit>().beginAddingToOrder(
          orderId: order.id,
          orderNumber: order.orderNumber,
          tableNumber: order.table,
          customerName: order.reference,
          diningTableId: order.diningTableId,
        );
    Navigator.of(context).pop();
    context.goToMenuPeriod();
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(order?.orderNumber ?? 'Modify order'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : order == null || _error != null
              ? Center(child: Text(_error ?? 'Order not found.'))
              : !order.isOpen
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'This order is completed or cancelled and can no longer be changed.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: [
                        Text(
                          'Table ${order.table.isEmpty ? '—' : order.table} · ${order.reference}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Total ${CurrencyFormatter.format(order.orderTotal)}',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 16),
                        for (final item in order.items) ...[
                          _LineEditor(
                            item: item,
                            busy: _busyLineId == item.id,
                            onDecrease: item.canChangeQuantity
                                ? () => _changeQuantity(item, item.quantity - 1)
                                : null,
                            onIncrease: item.canChangeQuantity
                                ? () => _changeQuantity(item, item.quantity + 1)
                                : null,
                            onCancel: item.isCancelled ? null : () => _cancelItem(item),
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 8),
                        AppButton(
                          label: 'Add items',
                          icon: Icons.add_rounded,
                          onPressed: () => _addItems(order),
                        ),
                      ],
                    ),
    );
  }
}

class _LineEditor extends StatelessWidget {
  const _LineEditor({
    required this.item,
    required this.busy,
    this.onDecrease,
    this.onIncrease,
    this.onCancel,
  });

  final OrderLineItemModel item;
  final bool busy;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final status = item.isCancelled
        ? 'Cancelled'
        : item.isServed
            ? 'Served'
            : 'In kitchen';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.productName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          decoration: item.isCancelled
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                  ),
                ),
                Text(status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${item.quantity} × ${CurrencyFormatter.format(item.foodUnitPrice)}',
            ),
            for (final addon in item.addOns)
              Text('+ ${addon.displayName}'),
            const SizedBox(height: 8),
            Text(
              CurrencyFormatter.format(item.computedLineTotal),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (!item.isCancelled) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onDecrease != null)
                    IconButton(
                      onPressed: busy ? null : onDecrease,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                  if (onIncrease != null)
                    IconButton(
                      onPressed: busy ? null : onIncrease,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  if (onCancel != null)
                    TextButton(
                      onPressed: busy ? null : onCancel,
                      child: const Text('Remove'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
