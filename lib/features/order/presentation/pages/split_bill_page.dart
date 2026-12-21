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
  final Map<String, int> _unitBill = {};
  int _billCount = 2;
  int _activeBill = 1;
  bool _hasLoaded = false;
  String? _selectedCustomerKey;

  static String _unitKey(String orderId, int itemIndex, int unitIndex) =>
      '$orderId::$itemIndex::$unitIndex';

  Iterable<String> _unitKeysForOrder(OrderModel order) sync* {
    for (var i = 0; i < order.items.length; i++) {
      if (order.items[i].isCancelled) continue;
      final quantity = order.items[i].quantity < 1 ? 1 : order.items[i].quantity;
      for (var unit = 0; unit < quantity; unit++) {
        yield _unitKey(order.id, i, unit);
      }
    }
  }

  Iterable<String> get _allUnitKeys sync* {
    for (final order in _matching) {
      yield* _unitKeysForOrder(order);
    }
  }

  Set<String> _keysOnBill(int billIndex) {
    return {
      for (final entry in _unitBill.entries)
        if (entry.value == billIndex) entry.key,
    };
  }

  /// Bill 1 shows what is still on it. Later bills show their own units
  /// plus anything still sitting on Bill 1, so a unit can be moved over.
  Set<String> _visibleKeysForActiveBill() {
    if (_activeBill == 0) return _keysOnBill(0);
    return {
      for (final entry in _unitBill.entries)
        if (entry.value == 0 || entry.value == _activeBill) entry.key,
    };
  }

  void _resetBills() {
    _unitBill
      ..clear()
      ..addEntries(_allUnitKeys.map((key) => MapEntry(key, 0)));
    _billCount = 2;
    _activeBill = 1;
  }

  double _roundMoney(double value) => double.parse(value.toStringAsFixed(2));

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
      _resetBills();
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
    if (_activeBill == 0 || !_unitBill.containsKey(key)) return;
    setState(() {
      _unitBill[key] = _unitBill[key] == _activeBill ? 0 : _activeBill;
    });
  }

  void _toggleOrderItems(OrderModel order) {
    if (_activeBill == 0) return;
    final keys = _unitKeysForOrder(order)
        .where((key) => _unitBill[key] == 0 || _unitBill[key] == _activeBill)
        .toList();
    final allOnThisBill =
        keys.isNotEmpty && keys.every((key) => _unitBill[key] == _activeBill);
    setState(() {
      for (final key in keys) {
        _unitBill[key] = allOnThisBill ? 0 : _activeBill;
      }
    });
  }

  void _selectAll() {
    if (_activeBill == 0) return;
    setState(() {
      for (final key in _visibleKeysForActiveBill()) {
        _unitBill[key] = _activeBill;
      }
    });
  }

  void _clearSelection() {
    if (_activeBill == 0) return;
    setState(() {
      for (final key in _keysOnBill(_activeBill)) {
        _unitBill[key] = 0;
      }
    });
  }

  void _addBill() {
    setState(() {
      _billCount++;
      _activeBill = _billCount - 1;
    });
  }

  List<OrderModel> _ordersForBill(int billIndex) {
    final result = <OrderModel>[];
    for (final order in _matching) {
      final items = <OrderLineItemModel>[];
      var selectedItemsTotal = 0.0;
      var orderItemsTotal = 0.0;

      for (var i = 0; i < order.items.length; i++) {
        final item = order.items[i];
        final quantity = item.quantity < 1 ? 1 : item.quantity;
        orderItemsTotal += item.computedLineTotal;

        var selectedQuantity = 0;
        var selectedTotal = 0.0;
        for (var unit = 0; unit < quantity; unit++) {
          final key = _unitKey(order.id, i, unit);
          if (_unitBill[key] != billIndex) continue;
          selectedQuantity++;
          selectedTotal += item.splitUnitTotal(unit);
        }
        if (selectedQuantity == 0) continue;

        selectedTotal = _roundMoney(selectedTotal);
        selectedItemsTotal += selectedTotal;
        items.add(item.forSplitQuantity(selectedQuantity, selectedTotal));
      }
      if (items.isEmpty) continue;

      selectedItemsTotal = _roundMoney(selectedItemsTotal);
      orderItemsTotal = _roundMoney(orderItemsTotal);
      final discountShare = order.discountAmount <= 0 || orderItemsTotal <= 0
          ? 0.0
          : _roundMoney(
              order.discountAmount * (selectedItemsTotal / orderItemsTotal),
            );
      final total = _roundMoney(selectedItemsTotal - discountShare);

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
          subtotalAmount: selectedItemsTotal,
          discount: discountShare,
          notes: order.notes,
        ),
      );
    }
    return result;
  }

  int get _selectedItemCount => _keysOnBill(_activeBill).length;

  double get _selectedTotal => _ordersForBill(_activeBill).fold(
        0.0,
        (sum, order) => sum + order.orderTotal,
      );

  Future<void> _printSplit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A customer name is required to print.')),
      );
      return;
    }

    final billsToPrint = <int>[
      for (var i = 0; i < _billCount; i++)
        if (_keysOnBill(i).isNotEmpty) i,
    ];
    if (billsToPrint.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one item to print.')),
      );
      return;
    }

    for (final billIndex in billsToPrint) {
      if (!mounted) return;
      final orders = _ordersForBill(billIndex);
      final total = orders.fold(0.0, (sum, order) => sum + order.orderTotal);
      final printed = await printCompiledBillReceipt(
        context,
        orders: orders,
        table: _selectedTableNumber,
        customerName: name,
        total: total,
        billLabel: 'Bill ${billIndex + 1}',
      );
      if (!printed) return;
    }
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
                _unitBill.clear();
                _billCount = 2;
                _activeBill = 1;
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
            selectedItemKeys: _keysOnBill(_activeBill),
            visibleItemKeys: _visibleKeysForActiveBill(),
            selectedItemCount: _selectedItemCount,
            selectedTotal: _selectedTotal,
            billCount: _billCount,
            activeBill: _activeBill,
            readOnly: _activeBill == 0,
            canPrint: _unitBill.isNotEmpty &&
                _nameController.text.trim().isNotEmpty,
            keyboardOpen: keyboardOpen,
            expandList: useSplit,
            showInlinePrint: useSplit,
            onToggleItem: _toggleItem,
            onToggleOrder: _toggleOrderItems,
            onSelectAll: _selectAll,
            onClearSelection: _clearSelection,
            onPrint: _printSplit,
            onSelectBill: (index) => setState(() => _activeBill = index),
            onAddBill: _addBill,
            onChangeCustomer: () => setState(() {
              _hasLoaded = false;
              _matching = const [];
              _unitBill.clear();
              _billCount = 2;
              _activeBill = 1;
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
              if (!keyboardOpen && _hasLoaded && _unitBill.isNotEmpty)
                _PrintBar(
                  total: _selectedTotal,
                  count: _selectedItemCount,
                  billLabel: 'Bill ${_activeBill + 1}',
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
    required this.visibleItemKeys,
    required this.selectedItemCount,
    required this.selectedTotal,
    required this.billCount,
    required this.activeBill,
    required this.readOnly,
    required this.canPrint,
    required this.keyboardOpen,
    required this.onToggleItem,
    required this.onToggleOrder,
    required this.onSelectAll,
    required this.onClearSelection,
    required this.onPrint,
    required this.onSelectBill,
    required this.onAddBill,
    this.expandList = true,
    this.showInlinePrint = true,
    this.onChangeCustomer,
  });

  final bool hasLoaded;
  final List<OrderModel> orders;
  final Set<String> selectedItemKeys;
  final Set<String> visibleItemKeys;
  final int selectedItemCount;
  final double selectedTotal;
  final int billCount;
  final int activeBill;
  final bool readOnly;
  final bool canPrint;
  final bool keyboardOpen;
  final bool expandList;
  final bool showInlinePrint;
  final ValueChanged<String> onToggleItem;
  final ValueChanged<OrderModel> onToggleOrder;
  final VoidCallback onSelectAll;
  final VoidCallback onClearSelection;
  final VoidCallback onPrint;
  final ValueChanged<int> onSelectBill;
  final VoidCallback onAddBill;
  final VoidCallback? onChangeCustomer;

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
              'Load orders for a guest. Bill 1 starts with every unit. Select units on Bill 2 to move them off Bill 1.',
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

    final visibleOrders = [
      for (final order in orders)
        if (order.items.asMap().entries.any((entry) {
          final quantity = entry.value.quantity < 1 ? 1 : entry.value.quantity;
          for (var unit = 0; unit < quantity; unit++) {
            if (visibleItemKeys.contains('${order.id}::${entry.key}::$unit')) {
              return true;
            }
          }
          return false;
        }))
          order,
    ];

    final orderCards = [
      for (var i = 0; i < visibleOrders.length; i++) ...[
        if (i > 0) const SizedBox(height: 12),
        _SelectableOrderCard(
          order: visibleOrders[i],
          selectedItemKeys: selectedItemKeys,
          visibleItemKeys: visibleItemKeys,
          readOnly: readOnly,
          onToggleOrder: () => onToggleOrder(visibleOrders[i]),
          onToggleItem: onToggleItem,
        ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expandList ? MainAxisSize.max : MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var i = 0; i < billCount; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Bill ${i + 1}'),
                  selected: activeBill == i,
                  onSelected: (_) => onSelectBill(i),
                ),
              ],
              const SizedBox(width: 8),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Bill'),
                onPressed: onAddBill,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Bill ${activeBill + 1} · $selectedItemCount units',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (!readOnly) ...[
              TextButton(
                onPressed: onSelectAll,
                child: const Text('All'),
              ),
              TextButton(
                onPressed: onClearSelection,
                child: const Text('None'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          readOnly
              ? 'Bill 1 keeps every unit that is not moved to another bill.'
              : 'Tick a unit to move it onto Bill ${activeBill + 1}. It leaves Bill 1.',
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
                      label: 'Print Bills',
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
    required this.visibleItemKeys,
    required this.readOnly,
    required this.onToggleOrder,
    required this.onToggleItem,
  });

  final OrderModel order;
  final Set<String> selectedItemKeys;
  final Set<String> visibleItemKeys;
  final bool readOnly;
  final VoidCallback onToggleOrder;
  final ValueChanged<String> onToggleItem;

  static String _key(String orderId, int itemIndex, int unitIndex) =>
      '$orderId::$itemIndex::$unitIndex';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final itemKeys = <String>[
      for (var i = 0; i < order.items.length; i++)
        for (var unit = 0;
            unit < (order.items[i].quantity < 1 ? 1 : order.items[i].quantity);
            unit++)
          if (visibleItemKeys.contains(_key(order.id, i, unit)))
            _key(order.id, i, unit),
    ];
    final selectedCount =
        itemKeys.where(selectedItemKeys.contains).length;
    final allSelected =
        itemKeys.isNotEmpty && selectedCount == itemKeys.length;
    final someSelected = selectedCount > 0 && !allSelected;
    var selectedTotal = 0.0;
    for (var i = 0; i < order.items.length; i++) {
      final item = order.items[i];
      final quantity = item.quantity < 1 ? 1 : item.quantity;
      for (var unit = 0; unit < quantity; unit++) {
        final key = _key(order.id, i, unit);
        if (!visibleItemKeys.contains(key)) continue;
        if (selectedItemKeys.contains(key)) {
          selectedTotal += item.splitUnitTotal(unit);
        }
      }
    }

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
              onTap: readOnly ? null : onToggleOrder,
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
              readOnly
                  ? 'Units still on this bill'
                  : 'Tap a unit to move it onto this bill',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < order.items.length; i++)
              if (_unitRows(order.items[i], i).isNotEmpty) ...[
                if (i > 0) const SizedBox(height: 6),
                ..._unitRows(order.items[i], i),
              ],
          ],
        ),
      ),
    );
  }

  List<Widget> _unitRows(OrderLineItemModel item, int itemIndex) {
    final quantity = item.quantity < 1 ? 1 : item.quantity;
    final rows = <Widget>[];
    for (var unit = 0; unit < quantity; unit++) {
      final key = _key(order.id, itemIndex, unit);
      if (!visibleItemKeys.contains(key)) continue;
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 6));
      rows.add(
        _SelectableItemRow(
          item: item,
          unitNumber: unit + 1,
          unitCount: quantity,
          amount: item.splitUnitTotal(unit),
          selected: selectedItemKeys.contains(key),
          onTap: readOnly ? null : () => onToggleItem(key),
        ),
      );
    }
    return rows;
  }
}

class _SelectableItemRow extends StatelessWidget {
  const _SelectableItemRow({
    required this.item,
    required this.unitNumber,
    required this.unitCount,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  final OrderLineItemModel item;
  final int unitNumber;
  final int unitCount;
  final double amount;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = unitCount > 1
        ? '1 × ${item.productName}  ($unitNumber of $unitCount)'
        : '1 × ${item.productName}';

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
                      title,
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
                CurrencyFormatter.format(amount),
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
    required this.billLabel,
    required this.isEnabled,
    required this.onPrint,
  });

  final double total;
  final int count;
  final String billLabel;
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
                      '$billLabel · $count unit${count == 1 ? '' : 's'}',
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
                  label: 'Print Bills',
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
