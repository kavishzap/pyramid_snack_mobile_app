import 'models/company_model.dart';
import 'local_company_service.dart';
import 'repositories/company_repository.dart';

class CompanyService {
  CompanyService({
    CompanyRepository? repository,
    LocalCompanyService? localCompanyService,
  })  : _repository = repository ?? CompanyRepository(),
        _local = localCompanyService ?? LocalCompanyService();

  final CompanyRepository _repository;
  final LocalCompanyService _local;

  /// Fetches the current tenant from Supabase and saves it locally.
  Future<CompanyModel?> syncForCurrentUser() async {
    final company = await _repository.getCurrentCompany();
    if (company == null) return null;

    await _local.save(company);
    return _local.load();
  }

  Future<CompanyModel?> getCachedCompany() => _local.load();

  Future<void> clearCache() => _local.clear();
}
