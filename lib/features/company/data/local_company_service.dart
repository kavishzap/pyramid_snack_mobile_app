import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/image_bytes_utils.dart';
import 'models/company_model.dart';

class LocalCompanyService {
  LocalCompanyService({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;
  static const _storageKey = 'local_company';
  static const _logoFileName = 'company_logo.cache';

  Future<SharedPreferences> get _preferences async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<File> get _logoFile async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_logoFileName');
  }

  bool _isRemoteLogo(String value) {
    return value.startsWith('http://') || value.startsWith('https://');
  }

  Future<void> save(CompanyModel company) async {
    final prefs = await _preferences;
    final logoFile = await _logoFile;
    var hasLocalLogo = false;
    String? logoUrl;

    final logoSource = company.companyLogo?.trim();
    if (logoSource != null && logoSource.isNotEmpty) {
      if (_isRemoteLogo(logoSource)) {
        logoUrl = logoSource;
        await _deleteLogoFile(logoFile);
      } else {
        final bytes = ImageBytesUtils.decodeBase64Image(logoSource);
        if (bytes != null && bytes.isNotEmpty) {
          await logoFile.writeAsBytes(bytes, flush: true);
          hasLocalLogo = true;
        } else {
          final existingFile = File(logoSource);
          if (await existingFile.exists()) {
            hasLocalLogo = true;
          } else {
            await _deleteLogoFile(logoFile);
          }
        }
      }
    } else {
      await _deleteLogoFile(logoFile);
    }

    await prefs.setString(
      _storageKey,
      jsonEncode({
        'id': company.id,
        'company_username': company.companyUsername,
        'address': company.address,
        'email': company.email,
        'phone': company.phone,
        'brn': company.brn,
        'vat_registered': company.vatRegistered,
        'vat_number': company.vatNumber,
        'vat_rate': company.vatRate,
        'currency_code': company.currencyCode,
        'logo_url': logoUrl,
        'is_active': company.isActive,
        'has_local_logo': hasLocalLogo,
      }),
    );
  }

  Future<CompanyModel?> load() async {
    final prefs = await _preferences;
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final logoFile = await _logoFile;
      final hasLocalLogo = json['has_local_logo'] == true;
      String? logo;

      if (hasLocalLogo && await logoFile.exists()) {
        logo = logoFile.path;
      } else {
        final logoUrl = json['logo_url'] as String?;
        if (logoUrl != null && logoUrl.isNotEmpty) {
          logo = logoUrl;
        }
      }

      return CompanyModel.fromJson({
        ...json,
        'logo_url': logo,
        'company_logo': logo,
        'name': json['name'] ?? json['company_username'],
      });
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await _preferences;
    await prefs.remove(_storageKey);
    await _deleteLogoFile(await _logoFile);
  }

  Future<void> _deleteLogoFile(File file) async {
    if (await file.exists()) {
      await file.delete();
    }
  }
}
