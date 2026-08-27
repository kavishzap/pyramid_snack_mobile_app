import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/printing/print_helper.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_decorations.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../menu/presentation/widgets/menu_empty_state.dart';
import '../../data/models/dining_table_model.dart';
import '../../data/models/order_line_item_model.dart';
import '../../data/models/order_model.dart';
import '../../data/repositories/dining_table_repository.dart';
import '../bloc/orders_cubit.dart';
import '../bloc/orders_state.dart';
import '../widgets/order_filter_widgets.dart';

class SplitBillPage extends StatefulWidget {
  const SplitBillPage({super.key});

  @override
  State<SplitBillPage> createState() => _SplitBillPageState();
}

class _SplitBillPageState extends State<SplitBillPage> {
  final _nameController = TextEditingController();
  final _tableRepository = DiningTableRepository();

  List<DiningTableModel> _tables = const [];
  String? _selectedTableId;
  bool _tablesLoading = true;
  String? _tablesError;

  List<OrderModel> _matching = const [];
  final Set<String> _selectedItemKeys = {};
  bool _hasLoaded = false;
  String? _selectedCustomerKey;

  static String _itemKey(String orderId, int index) => '$orderId::$index';

  Iterable<String> _keysForOrder(OrderModel order) sync* {
    for (var i = 0; i < order.items.length; i++) {
      yield _itemKey(order.id, i);
    }
  }

  Iterable<String> get _allItemKeys sync* {
    for (final order in _matching) {
      yield* _keysForOrder(order);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadTables();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadTables() async {
    setState(() {
      _tablesLoading = true;
      _tablesError = null;
    });
    try {
      final tables = await _tableRepository.getActiveTables();
      if (!mounted) return;
      setState(() {
        _tables = tables;
        _tablesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _tables = const [];
        _tablesLoading = false;
        _tablesError = 'Could not load tables.';
      });
    }
  }

  String? _tableIdForNumber(String tableNumber) {
    final number = int.tryParse(tableNumber.trim());
    if (number == null) return null;
    for (final table in _tables) {
      if (table.tableNumber == number) return table.id;
    }
    return null;
  }

  String get _selectedTableNumber {
    for (final table in _tables) {
      if (table.id == _selectedTableId) return '${table.tableNumber}';
    }
    return '';
  }

  void _loadMatching(List<OrderModel> orders) {
    final table = _selectedTableNumber.toLowerCase();
    final name = _nameController.text.trim().toLowerCase();

    if (table.isEmpty && name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose a customer, or pick a table or name.'),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    final matching = orders.where((order) {
      if (!order.isBillable) return false;
      final tableMatch =
          table.isEmpty || order.table.trim().toLowerCase() == table;
      final nameMatch =
          name.isEmpty || order.reference.trim().toLowerCase() == name;
      return tableMatch && nameMatch;
    }).toList();

    setState(() {
      _hasLoaded = true;
      _matching = matching;
      _selectedItemKeys
        ..clear()
        ..addAll(_allItemKeys);
    });
  }

  void _selectCustomer(CustomerOption customer, List<OrderModel> orders) {
    _nameController.text = customer.name;
    setState(() {
      _selectedTableId = _tableIdForNumber(customer.table);
      _selectedCustomerKey = '${customer.name.toLowerCase()}|${customer.table}';
    });
    _loadMatching(orders);
  }

  void _toggleItem(String key) {
    setState(() {
      if (_selectedItemKeys.contains(key)) {
        _selectedItemKeys.remove(key);
      } else {
        _selectedItemKeys.add(key);
      }
    });
  }

  void _toggleOrderItems(OrderModel order) {
    final keys = _keysForOrder(order).toList();
    final allSelected = keys.every(_selectedItemKeys.contains);
    setState(() {
      if (allSelected) {
        _selectedItemKeys.removeAll(keys);
      } else {
        _selectedItemKeys.addAll(keys);
      }
    });
  }

  void _selectAll() {
    setState(() {
      _selectedItemKeys
        ..clear()
        ..addAll(_allItemKeys);
    });
  }

  void _clearSelection() {
    setState(_selectedItemKeys.clear);
  }

  List<OrderModel> get _selectedPartialOrders {
    final result = <OrderModel>[];
    for (final order in _matching) {
      final items = <OrderLineItemModel>[];
      for (var i = 0; i < order.items.length; i++) {
        if (_selectedItemKeys.contains(_itemKey(order.id, i))) {
          items.add(order.items[i]);
        }
      }
      if (items.isEmpty) continue;
      final total =
          items.fold(0.0, (sum, item) => sum + item.computedLineTotal);
      result.add(
        OrderModel(
          id: order.id,
          orderNumber: order.orderNumber,
          orderDate: order.orderDate,
          createdAt: order.createdAt,
          table: order.table,
          reference: order.reference,
          orderTotal: total,
          statusValue: order.statusValue,
          items: items,
          diningTableId: order.diningTableId,
          notes: order.notes,
        ),
      );
    }
    return result;
  }

  int get _selectedItemCount => _selectedItemKeys.length;

  double get _selectedTotal => _selectedPartialOrders.fold(
        0.0,
        (sum, order) => sum + order.orderTotal,
      );

  void _printSplit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A customer name is required to print.')),
      );
      return;
    }
    final selected = _selectedPartialOrders;
    if (selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one item to print.')),
      );
      return;
    }

    printCompiledBillReceipt(
      context,
      orders: selected,
      table: _selectedTableNumber,
      customerName: name,
      total: _selectedTotal,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width > size.height;
    final useSplit = isLandscape && size.width >= 700;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final padding = useSplit ? 24.0 : 20.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text('Split Bill'),
      ),
      body: BlocBuilder<OrdersCubit, OrdersState>(
        builder: (context, state) {
          final billable = state.billableOrders;
          final tableNumber = _selectedTableNumber.trim().toLowerCase();
          final customers = CustomerOption.fromOrders(
            tableNumber.isEmpty
                ? billable
                : billable
                    .where(
                      (order) =>
                          order.table.trim().toLowerCase() == tableNumber,
                    )
                    .toList(),
          );

          if (billable.isEmpty) {
            return const MenuEmptyState(
              icon: Icons.call_split_rounded,
              title: 'Nothing to split',
              message: 'Open bills from the last 36 hours will appear here.',
            );
          }

          final picker = _PickerPane(
            scrollable: useSplit,
            tables: _tables,
            selectedTableId: _selectedTableId,
            tablesLoading: _tablesLoading,
            tablesError: _tablesError,
            nameController: _nameController,
            customers: customers,
            selectedCustomerKey: _selectedCustomerKey,
            onRetryTables: _loadTables,
            onTableChanged: (table) {
              setState(() {
                _selectedTableId = table?.id;
                _selectedCustomerKey = null;
                _hasLoaded = false;
                _matching = const [];
                _selectedItemKeys.clear();
              });
            },
            onNameChanged: (_) {
              setState(() => _selectedCustomerKey = null);
            },
            onSelectCustomer: (customer) =>
                _selectCustomer(customer, billable),
            onLoad: () => _loadMatching(billable),
          );

          final results = _ResultsPane(
            hasLoaded: _hasLoaded,
            orders: _matching,
            selectedItemKeys: _selectedItemKeys,
            selectedItemCount: _selectedItemCount,
            selectedTotal: _selectedTotal,
            canPrint: _selectedItemCount > 0 &&
                _nameController.text.trim().isNotEmpty,
            keyboardOpen: keyboardOpen,
            expandList: useSplit,
            showInlinePrint: useSplit,
            onToggleItem: _toggleItem,
            onToggleOrder: _toggleOrderItems,
            onSelectAll: _selectAll,
            onClearSelection: _clearSelection,
            onPrint: _printSplit,
            onChangeCustomer: () => setState(() {
              _hasLoaded = false;
              _matching = const [];
              _selectedItemKeys.clear();
              _selectedCustomerKey = null;
            }),
          );

          if (useSplit) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(padding, 8, padding, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 360, child: picker),
                    const SizedBox(width: 20),
                    Expanded(child: results),
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(padding, 8, padding, 20),
                  children: [
                    picker,
                    const SizedBox(height: 20),
                    results,
                  ],
                ),
              ),
              if (!keyboardOpen &&
                  _hasLoaded &&
                  _selectedItemCount > 0)
                _PrintBar(
                  total: _selectedTotal,
                  count: _selectedItemCount,
                  isEnabled: _nameController.text.trim().isNotEmpty,
                  onPrint: _printSplit,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PickerPane extends StatelessWidget {
  const _PickerPane({
    required this.tables,
    required this.selectedTableId,
    required this.tablesLoading,
    required this.nameController,
    required this.customers,
    required this.onRetryTables,
    required this.onTableChanged,
    required this.onNameChanged,
    required this.onSelectCustomer,
    required this.onLoad,
    this.scrollable = true,
    this.tablesError,
    this.selectedCustomerKey,
  });

  final List<DiningTableModel> tables;
  final String? selectedTableId;
  final bool tablesLoading;
  final String? tablesError;
  final TextEditingController nameController;
  final List<CustomerOption> customers;
  final String? selectedCustomerKey;
  final VoidCallback onRetryTables;
  final ValueChanged<DiningTableModel?> onTableChanged;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<CustomerOption> onSelectCustomer;
  final VoidCallback onLoad;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final children = <Widget>[
      DecoratedBox(
        decoration: AppDecorations.card(radius: 22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: AppDecorations.iconTile(
                      AppColors.accentSoft,
                      radius: 14,
                    ),
                    child: const Icon(
                      Icons.call_split_rounded,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose guest',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          'Then select which orders go on this bill',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DiningTableDropdown(
                tables: tables,
                selectedTableId: selectedTableId,
                isLoading: tablesLoading,
                error: tablesError,
                onRetry: onRetryTables,
                emptyLabel: 'Any table',
                onChanged: onTableChanged,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameController,
                onChanged: onNameChanged,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                scrollPadding: const EdgeInsets.only(bottom: 140),
                onSubmitted: (_) {
                  FocusScope.of(context).unfocus();
                  onLoad();
                },
                decoration: const InputDecoration(
                  labelText: 'Guest name',
                  hintText: 'Required to print',
                  filled: true,
                  fillColor: AppColors.surfaceMuted,
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
              ),
              const SizedBox(height: 14),
              AppButton(
                label: 'Load Orders',
                height: 48,
                onPressed: onLoad,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Text('Customers', style: theme.textTheme.titleMedium),
      const SizedBox(height: 10),
      if (customers.isEmpty)
        Text(
          selectedTableId == null
              ? 'No named guests in the last 36 hours.'
              : 'No named guests at this table.',
          style: theme.textTheme.bodyMedium,
        )
      else
        for (var i = 0; i < customers.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          CustomerSelectTile(
            customer: customers[i],
            selected: selectedCustomerKey ==
                '${customers[i].name.toLowerCase()}|${customers[i].table}',
            onTap: () => onSelectCustomer(customers[i]),
          ),
        ],
    ];

    if (scrollable) {
      return ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: children,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _ResultsPane extends StatelessWidget {
  const _ResultsPane({
    required this.hasLoaded,
    required this.orders,
    required this.selectedItemKeys,
    required this.selectedItemCount,
    required this.selectedTotal,
    required this.canPrint,
    required this.keyboardOpen,
    required this.onToggleItem,
    required this.onToggleOrder,
    required this.onSelectAll,
    required this.onClearSelection,
    required this.onPrint,
    this.expandList = true,
    this.showInlinePrint = true,
    this.onChangeCustomer,
  });

  final bool hasLoaded;
  final List<OrderModel> orders;
  final Set<String> selectedItemKeys;
  final int selectedItemCount;
  final double selectedTotal;
  final bool canPrint;
  final bool keyboardOpen;
  final bool expandList;
  final bool showInlinePrint;
  final ValueChanged<String> onToggleItem;
  final ValueChanged<OrderModel> onToggleOrder;
  final VoidCallback onSelectAll;
  final VoidCallback onClearSelection;
  final VoidCallback onPrint;
  final VoidCallback? onChangeCustomer;

  int get _totalItemCount =>
      orders.fold(0, (sum, order) => sum + order.items.length);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (!hasLoaded) {
      return DecoratedBox(
        decoration: AppDecorations.card(radius: 22),
        child: const MenuEmptyState(
          icon: Icons.touch_app_outlined,
          title: 'Pick a customer',
          message:
              'Load orders for a guest, then tick which items go on this split.',
        ),
      );
    }

    if (orders.isEmpty) {
      return DecoratedBox(
        decoration: AppDecorations.card(radius: 22),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const MenuEmptyState(
                icon: Icons.search_off_rounded,
                title: 'No matching orders',
                message: 'Try another table or guest name.',
              ),
              if (onChangeCustomer != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onChangeCustomer,
                  child: const Text('Change guest'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final orderCards = [
      for (var i = 0; i < orders.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _SelectableOrderCard(
          order: orders[i],
          selectedItemKeys: selectedItemKeys,
          onToggleOrder: () => onToggleOrder(orders[i]),
          onToggleItem: onToggleItem,
        ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expandList ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$selectedItemCount of $_totalItemCount items',
                style: theme.textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: onSelectAll,
              child: const Text('All'),
            ),
            TextButton(
              onPressed: onClearSelection,
              child: const Text('None'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Tick individual items for this bill. Leave the rest for another split.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        if (expandList)
          Expanded(
            child: ListView(
              children: orderCards,
            ),
          )
        else
          ...orderCards,
        if (showInlinePrint && !keyboardOpen) ...[
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: AppDecorations.card(radius: 18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'This split',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          CurrencyFormatter.format(selectedTotal),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: AppButton(
                      label: 'Print Split',
                      icon: Icons.print_outlined,
                      height: 48,
                      isEnabled: canPrint,
                      onPressed: onPrint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SelectableOrderCard extends StatelessWidget {
  const _SelectableOrderCard({
    required this.order,
    required this.selectedItemKeys,
    required this.onToggleOrder,
    required this.onToggleItem,
  });

  final OrderModel order;
  final Set<String> selectedItemKeys;
  final VoidCallback onToggleOrder;
  final ValueChanged<String> onToggleItem;

  static String _key(String orderId, int index) => '$orderId::$index';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemKeys = [
      for (var i = 0; i < order.items.length; i++) _key(order.id, i),
    ];
    final selectedCount =
        itemKeys.where(selectedItemKeys.contains).length;
    final allSelected =
        itemKeys.isNotEmpty && selectedCount == itemKeys.length;
    final someSelected = selectedCount > 0 && !allSelected;
    final selectedTotal = [
      for (var i = 0; i < order.items.length; i++)
        if (selectedItemKeys.contains(_key(order.id, i)))
          order.items[i].computedLineTotal,
    ].fold(0.0, (sum, value) => sum + value);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: someSelected || allSelected
              ? AppColors.accent.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onToggleOrder,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      allSelected
                          ? Icons.check_box_rounded
                          : someSelected
                              ? Icons.indeterminate_check_box_rounded
                              : Icons.check_box_outline_blank_rounded,
                      color: allSelected || someSelected
                          ? AppColors.accent
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        order.orderNumber,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      CurrencyFormatter.format(selectedTotal),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tap items to include · header selects whole order',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < order.items.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _SelectableItemRow(
                item: order.items[i],
                selected: selectedItemKeys.contains(_key(order.id, i)),
                onTap: () => onToggleItem(_key(order.id, i)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SelectableItemRow extends StatelessWidget {
  const _SelectableItemRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final OrderLineItemModel item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: selected ? AppColors.accentSoft : AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: selected ? AppColors.accent : AppColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.quantity} × ${item.productName}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final addon in item.addOns)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '+ ${addon.displayName}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    if (item.specialInstructions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Note: ${item.specialInstructions}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                CurrencyFormatter.format(item.computedLineTotal),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrintBar extends StatelessWidget {
  const _PrintBar({
    required this.total,
    required this.count,
    required this.isEnabled,
    required this.onPrint,
  });

  final double total;
  final int count;
  final bool isEnabled;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count item${count == 1 ? '' : 's'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    Text(
                      CurrencyFormatter.format(total),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 170,
                child: AppButton(
                  label: 'Print Split',
                  icon: Icons.print_outlined,
                  height: 48,
                  isEnabled: isEnabled,
                  onPressed: onPrint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
