import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/dining_table_model.dart';

class DiningTableRepository {
  DiningTableRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<DiningTableModel>> getActiveTables() async {
    final response = await _client
        .from('dining_tables')
        .select('id, table_number, capacity, is_active')
        .eq('is_active', true)
        .order('table_number', ascending: true);

    return (response as List)
        .map((item) => DiningTableModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
