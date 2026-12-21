import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app.dart';
import '../../../../core/printing/print_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../order/data/models/dining_table_model.dart';
import '../../../order/data/models/order_model.dart';
import '../../../order/data/repositories/dining_table_repository.dart';
import '../../../order/data/repositories/order_repository.dart';
import '../bloc/cart_cubit.dart';
import '../widgets/cart_line_item.dart';
import '../widgets/menu_empty_state.dart';
import '../widgets/order_confirmed_dialog.dart';

String _formatOrderError(Object error) {
  if (error is StateError) return error.message;
  if (error is PostgrestException) {
    final message = error.message.toLowerCase();
    if (message.contains('kitchen_done') ||
        (message.contains('status') &&
            (message.contains('schema cache') || message.contains('column')))) {
      return 'Run db/migrations/add_order_modification.sql in the Supabase SQL editor, then try again.';
    }
    if (message.contains('discount_amount') ||
        message.contains('subtotal_amount')) {
      return 'Discount columns are missing in Supabase. Run the SQL migration for orders.subtotal_amount and orders.discount_amount, then try again.';
    }
    final details = error.details?.toString();
    if (details != null && details.isNotEmpty) {
      return '${error.message} ($details)';
    }
    return error.message;
  }
  if (error is AuthException) return error.message;
  return error.toString();
}

class CartPage extends StatefulWidget {
  const CartPage({
    super.key,
    required this.orderRepository,
  });

  final OrderRepository orderRepository;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;
  late final TextEditingController _discountController;
  final _tableRepository = DiningTableRepository();

  List<DiningTableModel> _tables = const [];
  String? _selectedTableId;
  bool _tablesLoading = true;
  String? _tablesError;

  @override
  void initState() {
    super.initState();
    final cartState = context.read<CartCubit>().state;
    _nameController = TextEditingController(text: cartState.customerName);
    _notesController = TextEditingController(text: cartState.notes);
    _discountController = TextEditingController(
      text: cartState.discountAmount > 0
          ? cartState.discountAmount.toStringAsFixed(2)
          : '',
    );
    _loadTables(cartState.tableNumber);
  }

  Future<void> _loadTables(String savedTableNumber) async {
    setState(() {
      _tablesLoading = true;
      _tablesError = null;
    });

    try {
      final tables = await _tableRepository.getActiveTables();
      if (!mounted) return;

      String? selectedId;
      final savedNumber = int.tryParse(savedTableNumber.trim());
      if (savedNumber != null) {
        for (final table in tables) {
          if (table.tableNumber == savedNumber) {
            selectedId = table.id;
            break;
          }
        }
      }

      setState(() {
        _tables = tables;
        _selectedTableId = selectedId;
        _tablesLoading = false;
      });

      if (selectedId != null && savedNumber != null) {
        context.read<CartCubit>().selectDiningTable(
          tableNumber: '$savedNumber',
          diningTableId: selectedId,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _tables = const [];
        _tablesLoading = false;
        _tablesError = 'Could not load tables. Please try again.';
      });
    }
  }

  void _onTableSelected(String? tableId) {
    setState(() => _selectedTableId = tableId);
    if (tableId == null) {
      context.read<CartCubit>().selectDiningTable(tableNumber: '');
      return;
    }

    for (final table in _tables) {
      if (table.id == tableId) {
        context.read<CartCubit>().selectDiningTable(
          tableNumber: '${table.tableNumber}',
          diningTableId: table.id,
        );
        return;
      }
    }
  }

  DiningTableModel? get _selectedTable {
    for (final table in _tables) {
      if (table.id == _selectedTableId) return table;
    }
    return null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useSplit = isLandscape && size.width >= 700;
    final horizontalPadding = useSplit ? 28.0 : 20.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: BlocBuilder<CartCubit, CartState>(
          builder: (context, state) {
            return Text(
              state.isEditingOrder
                  ? 'Add to ${state.editingOrderNumber ?? 'order'}'
                  : 'Review Order',
            );
          },
        ),
      ),
      body: BlocBuilder<CartCubit, CartState>(
        builder: (context, state) {
          if (state.items.isEmpty) {
            return MenuEmptyState(
              icon: Icons.shopping_cart_outlined,
              title: 'Your cart is empty',
              message: 'Add items from the menu to start an order.',
              actionLabel: 'Back to Menu',
              onAction: () => context.pop(),
            );
          }

          if (useSplit) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  8,
                  horizontalPadding,
                  12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 2,
                      child: _OrderFormPane(
                        state: state,
                        tableField: _tableField(),
                        nameField: _nameField(),
                        discountField: _discountField(state),
                        notesField: _notesField(),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Container(
                      width: 1,
                      color: AppColors.border,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _ItemsPane(
                              state: state,
                              compact: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _LandscapeCheckoutBar(
                            state: state,
                            selectedTable: _selectedTable,
                            onConfirm: () => _confirmOrder(context, state),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    isLandscape ? 4 : 8,
                    horizontalPadding,
                    12,
                  ),
                  children: [
                    Text(
                      'Check details before sending',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    SizedBox(height: isLandscape ? 12 : 16),
                    _DetailsCard(
                      compact: isLandscape,
                      tableField: _tableField(),
                      nameField: _nameField(),
                      discountField: _discountField(state),
                      notesField: _notesField(),
                    ),
                    SizedBox(height: isLandscape ? 16 : 20),
                    _SummaryCard(
                      itemCount: state.totalItems,
                      subtotal: state.subtotal,
                      discount: state.discountAmount,
                      total: state.total,
                      table: _selectedTable,
                    ),
                    SizedBox(height: isLandscape ? 16 : 20),
                    _ItemsHeader(count: state.totalItems),
                    const SizedBox(height: 12),
                    ...List.generate(state.items.length, (index) {
                      return CartLineItem(
                        item: state.items[index],
                        index: index,
                        onRemove: () =>
                            context.read<CartCubit>().removeItem(index),
                        onQuantityChanged: (qty) => context
                            .read<CartCubit>()
                            .updateQuantity(index, qty),
                      );
                    }),
                    if (state.submitError != null) ...[
                      const SizedBox(height: 8),
                      _ErrorBanner(message: state.submitError!),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: BlocBuilder<CartCubit, CartState>(
        builder: (context, state) {
          if (state.items.isEmpty || useSplit) {
            return const SizedBox.shrink();
          }
          return _ConfirmBar(
            state: state,
            selectedTable: _selectedTable,
            onConfirm: () => _confirmOrder(context, state),
          );
        },
      ),
    );
  }

  Widget _tableField() {
    final editing = context.read<CartCubit>().state.isEditingOrder;
    return IgnorePointer(
      ignoring: editing,
      child: _TableDropdown(
        tables: _tables,
        selectedTableId: _selectedTableId,
        isLoading: _tablesLoading,
        error: _tablesError,
        onChanged: _onTableSelected,
        onRetry: () => _loadTables(
          context.read<CartCubit>().state.tableNumber,
        ),
      ),
    );
  }

  Widget _nameField() {
    final editing = context.read<CartCubit>().state.isEditingOrder;
    return TextField(
      controller: _nameController,
      readOnly: editing,
      onChanged: editing ? null : context.read<CartCubit>().updateCustomerName,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      decoration: const InputDecoration(
        labelText: 'Customer name *',
        hintText: 'Who is this order for?',
        filled: true,
        fillColor: AppColors.surfaceMuted,
        prefixIcon: Icon(Icons.person_outline_rounded),
      ),
    );
  }

  Widget _notesField() {
    if (context.read<CartCubit>().state.isEditingOrder) {
      return const Text('New items are added to this open bill.');
    }
    return TextField(
      controller: _notesController,
      onChanged: context.read<CartCubit>().updateNotes,
      minLines: 2,
      maxLines: 3,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.newline,
      decoration: const InputDecoration(
        labelText: 'Notes',
        hintText: 'Allergies, special requests…',
        alignLabelWithHint: true,
        filled: true,
        fillColor: AppColors.surfaceMuted,
        prefixIcon: Icon(Icons.sticky_note_2_outlined),
      ),
    );
  }

  Widget _discountField(CartState state) {
    if (state.isEditingOrder) {
      return const SizedBox.shrink();
    }
    return TextField(
      controller: _discountController,
      onChanged: (value) {
        final parsed = double.tryParse(value.replaceAll(',', '').trim()) ?? 0;
        context.read<CartCubit>().updateDiscountAmount(parsed);
      },
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(
        labelText: 'Discount',
        hintText: '0.00',
        filled: true,
        fillColor: AppColors.surfaceMuted,
        prefixIcon: const Icon(Icons.local_offer_outlined),
        prefixText: 'Rs ',
        errorText: state.hasValidDiscount
            ? null
            : 'Discount cannot exceed subtotal',
      ),
    );
  }

  Future<void> _confirmOrder(BuildContext context, CartState state) async {
    final cartCubit = context.read<CartCubit>();
    cartCubit.setSubmitting(true);
    cartCubit.setSubmitError(null);

    try {
      final tableNumber = int.tryParse(state.tableNumber.trim());
      if (tableNumber == null) {
        cartCubit.setSubmitError('Please select a table.');
        return;
      }

      if (!state.isEditingOrder && !state.hasValidDiscount) {
        cartCubit.setSubmitError('Discount cannot exceed the order subtotal.');
        return;
      }

      if (state.isEditingOrder) {
        final newLineIds = await widget.orderRepository.addItemsToOrder(
          orderId: state.editingOrderId!,
          items: state.items,
        );
        final orderNumber = state.editingOrderNumber ?? 'order';
        final order =
            await widget.orderRepository.getOrderById(state.editingOrderId!);
        if (!context.mounted) return;
        cartCubit.clearCart();
        final sendToKitchen = await showOrderConfirmedDialog(
          context: context,
          orderNumber: orderNumber,
          title: 'Items Added',
          message: 'Send the new items to the kitchen?',
        );
        if (!context.mounted) return;
        if (sendToKitchen && order != null) {
          final addedIds = newLineIds.toSet();
          final added = OrderModel(
            id: order.id,
            orderNumber: order.orderNumber,
            orderDate: order.orderDate,
            createdAt: DateTime.now(),
            table: order.table,
            reference: order.reference,
            orderTotal: order.orderTotal,
            statusValue: order.statusValue,
            items: order.items
                .where((item) => addedIds.contains(item.id))
                .toList(),
          );
          if (added.items.isNotEmpty) {
            await printKitchenTicket(context, added);
          }
        }
        if (!context.mounted) return;
        context.goToOrders();
        return;
      }

      final created = await widget.orderRepository.createOrder(
        items: state.items,
        tableNumber: tableNumber,
        clientName: state.customerName.trim(),
        diningTableId: state.diningTableId,
        notes: state.notes.trim().isEmpty ? null : state.notes.trim(),
        discountAmount: state.discountAmount,
      );

      if (!context.mounted) return;

      cartCubit.clearCart();

      final sendToKitchen = await showOrderConfirmedDialog(
        context: context,
        orderNumber: created.orderNumber,
      );

      if (!context.mounted) return;

      if (sendToKitchen) {
        final order =
            await widget.orderRepository.getOrderById(created.orderId);
        if (!context.mounted) return;
        if (order != null) {
          await printKitchenTicket(context, order);
        }
      }

      if (!context.mounted) return;

      if (created.journalWarning != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Order saved, but journal entry failed: ${created.journalWarning}',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }

      context.goToHome();
    } on StateError catch (error) {
      cartCubit.setSubmitError(error.message);
    } on PostgrestException catch (error) {
      cartCubit.setSubmitError(_formatOrderError(error));
    } on AuthException catch (error) {
      cartCubit.setSubmitError(error.message);
    } catch (error) {
      cartCubit.setSubmitError(_formatOrderError(error));
    } finally {
      cartCubit.setSubmitting(false);
    }
  }
}

class _OrderFormPane extends StatelessWidget {
  const _OrderFormPane({
    required this.state,
    required this.tableField,
    required this.nameField,
    required this.discountField,
    required this.notesField,
  });

  final CartState state;
  final Widget tableField;
  final Widget nameField;
  final Widget discountField;
  final Widget notesField;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Order details',
          style: theme.textTheme.headlineSmall?.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 4),
        Text(
          'Table, guest, discount and notes.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DetailsCard(
                  compact: true,
                  tableField: tableField,
                  nameField: nameField,
                  discountField: discountField,
                  notesField: notesField,
                ),
                if (state.submitError != null) ...[
                  const SizedBox(height: 12),
                  _ErrorBanner(message: state.submitError!),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LandscapeCheckoutBar extends StatelessWidget {
  const _LandscapeCheckoutBar({
    required this.state,
    required this.onConfirm,
    this.selectedTable,
  });

  final CartState state;
  final DiningTableModel? selectedTable;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: AppDecorations.card(radius: 18),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selectedTable != null)
                    Text(
                      'Table ${selectedTable!.tableNumber} · ${state.totalItems} items',
                      style: theme.textTheme.bodyMedium,
                    )
                  else
                    Text(
                      '${state.totalItems} items',
                      style: theme.textTheme.bodyMedium,
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _LandscapeTotalChip(
                        label: 'Subtotal',
                        value: CurrencyFormatter.format(state.subtotal),
                      ),
                      if (state.discountAmount > 0)
                        _LandscapeTotalChip(
                          label: 'Discount',
                          value:
                              '- ${CurrencyFormatter.format(state.discountAmount)}',
                          valueColor: AppColors.success,
                        ),
                      _LandscapeTotalChip(
                        label: 'Total',
                        value: CurrencyFormatter.format(state.total),
                        emphasized: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 220,
              child: AppButton(
                label: state.isEditingOrder ? 'Add to order' : 'Confirm Order',
                icon: Icons.check_rounded,
                isLoading: state.isSubmitting,
                isEnabled: state.canSubmit,
                onPressed: onConfirm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LandscapeTotalChip extends StatelessWidget {
  const _LandscapeTotalChip({
    required this.label,
    required this.value,
    this.valueColor,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: emphasized ? AppColors.accentSoft : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: (emphasized
                    ? theme.textTheme.titleMedium
                    : theme.textTheme.bodyLarge)
                ?.copyWith(
              color: valueColor ??
                  (emphasized ? AppColors.accent : AppColors.textPrimary),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemsPane extends StatelessWidget {
  const _ItemsPane({
    required this.state,
    required this.compact,
  });

  final CartState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ItemsHeader(count: state.totalItems),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: compact ? 8 : 16),
            itemCount: state.items.length,
            itemBuilder: (context, index) {
              final item = state.items[index];
              return CartLineItem(
                item: item,
                index: index,
                onRemove: () => context.read<CartCubit>().removeItem(index),
                onQuantityChanged: (qty) =>
                    context.read<CartCubit>().updateQuantity(index, qty),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({
    required this.compact,
    required this.tableField,
    required this.nameField,
    required this.discountField,
    required this.notesField,
  });

  final bool compact;
  final Widget tableField;
  final Widget nameField;
  final Widget discountField;
  final Widget notesField;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: AppDecorations.card(radius: 22),
      child: Padding(
        padding: EdgeInsets.all(compact ? 16 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: compact ? 44 : 48,
                  height: compact ? 44 : 48,
                  decoration: AppDecorations.iconTile(
                    AppColors.accentSoft,
                    radius: 14,
                  ),
                  child: const Icon(
                    Icons.table_restaurant_rounded,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Table & guest', style: theme.textTheme.titleMedium),
                      Text(
                        'Required before confirming',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 14 : 16),
            tableField,
            const SizedBox(height: 12),
            nameField,
            const SizedBox(height: 12),
            discountField,
            const SizedBox(height: 12),
            notesField,
          ],
        ),
      ),
    );
  }
}

class _ItemsHeader extends StatelessWidget {
  const _ItemsHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('Items', style: Theme.of(context).textTheme.titleLarge),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.accentSoft,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              color: AppColors.accent,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.itemCount,
    required this.subtotal,
    required this.discount,
    required this.total,
    this.table,
  });

  final int itemCount;
  final double subtotal;
  final double discount;
  final double total;
  final DiningTableModel? table;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: AppDecorations.card(radius: 20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Text('Items', style: theme.textTheme.bodyMedium),
                const Spacer(),
                Text('$itemCount', style: theme.textTheme.titleMedium),
              ],
            ),
            if (table != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Table', style: theme.textTheme.bodyMedium),
                  const Spacer(),
                  Text(
                    'Table ${table!.tableNumber}',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Subtotal', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  CurrencyFormatter.format(subtotal),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            if (discount > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Discount', style: theme.textTheme.bodyMedium),
                  const Spacer(),
                  Text(
                    '- ${CurrencyFormatter.format(discount)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Total', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  CurrencyFormatter.format(total),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmBar extends StatelessWidget {
  const _ConfirmBar({
    required this.state,
    required this.onConfirm,
    this.selectedTable,
  });

  final CartState state;
  final DiningTableModel? selectedTable;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      selectedTable == null
                          ? '${state.totalItems} items · ${CurrencyFormatter.format(state.total)}'
                          : 'Table ${selectedTable!.tableNumber} · ${state.totalItems} items · ${CurrencyFormatter.format(state.total)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (state.discountAmount > 0) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Discount ${CurrencyFormatter.format(state.discountAmount)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              AppButton(
                label: state.isEditingOrder ? 'Add to order' : 'Confirm Order',
                icon: Icons.check_rounded,
                isLoading: state.isSubmitting,
                isEnabled: state.canSubmit,
                onPressed: onConfirm,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.error,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TableDropdown extends StatelessWidget {
  const _TableDropdown({
    required this.tables,
    required this.selectedTableId,
    required this.isLoading,
    required this.error,
    required this.onChanged,
    required this.onRetry,
  });

  final List<DiningTableModel> tables;
  final String? selectedTableId;
  final bool isLoading;
  final String? error;
  final ValueChanged<String?> onChanged;
  final VoidCallback onRetry;

  InputDecoration _decoration({String? errorText}) {
    return InputDecoration(
      labelText: 'Table *',
      hintText: 'Select a table',
      filled: true,
      fillColor: AppColors.surfaceMuted,
      prefixIcon: const Icon(Icons.chair_alt_outlined),
      errorText: errorText,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return InputDecorator(
        decoration: _decoration(),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(
              'Loading tables…',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppColors.textTertiary,
                  ),
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return InputDecorator(
        decoration: _decoration(errorText: error),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ),
      );
    }

    if (tables.isEmpty) {
      return InputDecorator(
        decoration: _decoration(errorText: 'No active tables found.'),
        child: Text(
          'Ask an admin to add dining tables first.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    return DropdownButtonFormField<String>(
      value: selectedTableId,
      isExpanded: true,
      decoration: _decoration(),
      items: [
        for (final table in tables)
          DropdownMenuItem<String>(
            value: table.id,
            child: Text(table.label),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
