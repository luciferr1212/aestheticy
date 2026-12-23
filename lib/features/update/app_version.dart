/// Application version resolution using `package_info_plus` with safe fallback.
library;

import 'package:package_info_plus/package_info_plus.dart';

import '../../diagnostics/app_logger.dart';
import 'app_version_value.dart';

export 'app_version_value.dart';

/// Reads the running app's version and build number from the OS executable
/// resource via `package_info_plus`, falling back to [fallbackVersion] (which
/// defaults to `--dart-define=APP_VERSION` / pubspec version) if unavailable.
class PackageInfoAppVersionProvider implements AppVersionProvider {
  final Future<PackageInfo> Function() _loader;
  final AppVersion _fallback;
  AppVersion? _cached;

  /// Creates a [PackageInfoAppVersionProvider].
  PackageInfoAppVersionProvider({
    Future<PackageInfo> Function()? packageInfoLoader,
    String fallbackVersion = kAppVersionFallback,
  })  : _loader = packageInfoLoader ?? PackageInfo.fromPlatform,
        _fallback = AppVersion.tryParse(fallbackVersion) ?? AppVersion.unknown;

  @override
  AppVersion get cachedVersion => _cached ?? _fallback;

  @override
  Future<AppVersion> getCurrentVersion() async {
    final existing = _cached;
    if (existing != null) return existing;

    try {
      final info = await _loader();
      final parsed = AppVersion.tryParseParts(info.version, info.buildNumber);
      if (parsed != null) {
        _cached = parsed;
        return parsed;
      }
      AppLogger.instance.warn(
        'Update',
        'Unparseable PackageInfo version "${info.version}+${info.buildNumber}"; '
            'falling back to ${_fallback.fullVersion}',
      );
    } catch (e, st) {
      AppLogger.instance.warn(
        'Update',
        'Failed reading PackageInfo version; falling back to ${_fallback.fullVersion}',
        e,
        st,
      );
    }
    _cached = _fallback;
    return _fallback;
  }
}
