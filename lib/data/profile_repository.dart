import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'models/enums.dart';
import 'settings_repository.dart';

/// One business profile: hawala (money changer) or khoraka (grocery shop).
class BusinessProfile {
  const BusinessProfile({this.name, this.phone, this.logoPath});

  final String? name;
  final String? phone;
  final String? logoPath;

  bool get isEmpty => name == null && phone == null && logoPath == null;
}

class ProfileRepository {
  ProfileRepository(this._settings);

  final SettingsRepository _settings;

  String _nameKey(Section s) => '${s.name}_profile_name';
  String _phoneKey(Section s) => '${s.name}_profile_phone';
  String _logoKey(Section s) => '${s.name}_profile_logo';

  Future<BusinessProfile> getProfile(Section section) async {
    final name = await _settings.getValue(_nameKey(section));
    final phone = await _settings.getValue(_phoneKey(section));
    final logoPath = await _settings.getValue(_logoKey(section));
    return BusinessProfile(name: name, phone: phone, logoPath: logoPath);
  }

  Future<void> setName(Section section, String name) =>
      _settings.setValue(_nameKey(section), name);

  Future<void> setPhone(Section section, String phone) =>
      _settings.setValue(_phoneKey(section), phone);

  /// Copies the picked image into the app's own folder and saves its path,
  /// so the original file (which may disappear) is never relied on.
  Future<void> setLogo(Section section, String sourcePath) async {
    final dir = await getApplicationSupportDirectory();
    final ext = sourcePath.split('.').last;
    final dest = File('${dir.path}/logo_${section.name}.$ext');
    await File(sourcePath).copy(dest.path);
    await _settings.setValue(_logoKey(section), dest.path);
  }
}