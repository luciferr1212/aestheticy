/// Pure-Dart application version value type and abstract provider contract.
///
/// Kept free of Flutter / platform plugin imports so CLI tools under `tool/`
/// can share version parsing and comparison logic directly via `dart run`.
library;

/// Compile-time fallback version string (matches `pubspec.yaml` unless
/// overridden via `--dart-define=APP_VERSION=x.y.z+b`).
const String kAppVersionFallback = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '0.9.0+1',
);

/// Semantic version with integer build number (`major.minor.patch+build`).
final class AppVersion implements Comparable<AppVersion> {
  static final RegExp _versionPattern = RegExp(
    r'^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$',
  );

  /// Fallback sentinel when no valid version can be parsed.
  static const AppVersion unknown = AppVersion(
    major: 0,
    minor: 0,
    patch: 0,
    build: 0,
  );

  /// Major version component (>= 0).
  final int major;

  /// Minor version component (>= 0).
  final int minor;

  /// Patch version component (>= 0).
  final int patch;

  /// Monotonic integer build number (>= 0).
  final int build;

  /// Creates an [AppVersion].
  const AppVersion({
    required this.major,
    required this.minor,
    required this.patch,
    this.build = 0,
  })  : assert(major >= 0),
        assert(minor >= 0),
        assert(patch >= 0),
        assert(build >= 0);

  /// Parses strings of the form `"0.9.0"` or `"0.9.0+1"`.
  ///
  /// Returns `null` if [raw] is empty or does not strictly match
  /// `major.minor.patch` with an optional `+build` integer suffix.
  static AppVersion? tryParse(String raw) {
    final trimmed = raw.trim();
    final match = _versionPattern.firstMatch(trimmed);
    if (match == null) return null;

    final major = int.tryParse(match.group(1)!);
    final minor = int.tryParse(match.group(2)!);
    final patch = int.tryParse(match.group(3)!);
    final buildStr = match.group(4);
    final build = buildStr == null ? 0 : int.tryParse(buildStr);

    if (major == null || minor == null || patch == null || build == null) {
      return null;
    }
    if (major < 0 || minor < 0 || patch < 0 || build < 0) {
      return null;
    }
    return AppVersion(major: major, minor: minor, patch: patch, build: build);
  }

  /// Parses separate [version] (e.g. `"0.9.0"` or `"0.9.0+1"`) and optional
  /// [buildNumber] (e.g. `"1"` or `""`) as returned by platform version APIs.
  static AppVersion? tryParseParts(String version, [String buildNumber = '']) {
    final trimmedVersion = version.trim();
    final trimmedBuild = buildNumber.trim();
    if (trimmedVersion.isEmpty) return null;

    if (trimmedVersion.contains('+')) {
      return tryParse(trimmedVersion);
    }
    if (trimmedBuild.isEmpty) {
      return tryParse(trimmedVersion);
    }
    return tryParse('$trimmedVersion+$trimmedBuild');
  }

  /// Strict parser that throws a [FormatException] when [raw] is invalid.
  factory AppVersion.parse(String raw) {
    final parsed = tryParse(raw);
    if (parsed == null) {
      throw FormatException('Invalid AppVersion string: "$raw"');
    }
    return parsed;
  }

  /// Semantic version without build suffix (`"0.9.0"`).
  String get semanticVersion => '$major.$minor.$patch';

  /// Display version including `+build` when [build] > 0 (`"0.9.0+1"`).
  String get fullVersion => build > 0 ? '$major.$minor.$patch+$build' : semanticVersion;

  @override
  int compareTo(AppVersion other) {
    final byMajor = major.compareTo(other.major);
    if (byMajor != 0) return byMajor;
    final byMinor = minor.compareTo(other.minor);
    if (byMinor != 0) return byMinor;
    final byPatch = patch.compareTo(other.patch);
    if (byPatch != 0) return byPatch;
    return build.compareTo(other.build);
  }

  bool operator <(AppVersion other) => compareTo(other) < 0;
  bool operator <=(AppVersion other) => compareTo(other) <= 0;
  bool operator >(AppVersion other) => compareTo(other) > 0;
  bool operator >=(AppVersion other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppVersion &&
          major == other.major &&
          minor == other.minor &&
          patch == other.patch &&
          build == other.build;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);

  @override
  String toString() => fullVersion;
}

/// Abstract provider resolving the running application's version.
abstract class AppVersionProvider {
  /// Returns the running application's version (may resolve asynchronously
  /// from platform executable metadata on first call).
  Future<AppVersion> getCurrentVersion();

  /// Synchronously returns the cached version (or fallback before init).
  AppVersion get cachedVersion;
}

/// Deterministic [AppVersionProvider] returning a fixed [AppVersion].
class StaticAppVersionProvider implements AppVersionProvider {
  final AppVersion _version;

  /// Creates a [StaticAppVersionProvider].
  const StaticAppVersionProvider(this._version);

  @override
  Future<AppVersion> getCurrentVersion() async => _version;

  @override
  AppVersion get cachedVersion => _version;
}
