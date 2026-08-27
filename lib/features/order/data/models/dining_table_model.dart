import 'package:equatable/equatable.dart';

class DiningTableModel extends Equatable {
  const DiningTableModel({
    required this.id,
    required this.tableNumber,
    this.capacity,
    this.isActive = true,
  });

  final String id;
  final int tableNumber;
  final int? capacity;
  final bool isActive;

  String get label {
    if (capacity == null || capacity == 0) {
      return 'Table $tableNumber';
    }
    return 'Table $tableNumber  ·  $capacity seats';
  }

  factory DiningTableModel.fromJson(Map<String, dynamic> json) {
    return DiningTableModel(
      id: json['id']?.toString() ?? '',
      tableNumber: _parseInt(json['table_number']),
      capacity: _parseNullableInt(json['capacity']),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  @override
  List<Object?> get props => [id, tableNumber, capacity, isActive];
}
