import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/company_model.dart';

class CompanyRepository {
  CompanyRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _select =
      'id, name, slug, address, phone, email, logo_url, is_active, '
      'brn, vat_registered, vat_number, vat_rate, currency_code';

  Future<CompanyModel?> getCurrentCompany() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const AuthException('No authenticated user found.');
    }

    final response = await _client
        .from('tenants')
        .select(_select)
        .eq('owner_id', userId)
        .maybeSingle();

    if (response == null) return null;
    return CompanyModel.fromJson(response);
  }
}
