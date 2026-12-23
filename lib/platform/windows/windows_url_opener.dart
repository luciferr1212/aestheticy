/// Windows implementation of [UrlOpener] using `rundll32.exe` (no shell).
library;

import 'dart:io';

import '../../diagnostics/app_logger.dart';
import '../url_opener.dart';

/// Opens strictly validated `https://` URLs in the default Windows browser
/// without invoking `cmd.exe`.
class WindowsUrlOpener implements UrlOpener {
  static final RegExp _unsafeUrlChars = RegExp(r'[\s"<>|`^]');

  /// Creates a [WindowsUrlOpener].
  const WindowsUrlOpener();

  @override
  Future<bool> openUrl(Uri uri) async {
    if (!Platform.isWindows) return false;
    final raw = uri.toString();
    if (uri.scheme.toLowerCase() != 'https' ||
        uri.host.trim().isEmpty ||
        uri.userInfo.isNotEmpty ||
        _unsafeUrlChars.hasMatch(raw)) {
      AppLogger.instance.warn(
        'UrlOpener',
        'Rejected unsafe external URL for browser launch',
      );
      return false;
    }

    try {
      await Process.start(
        'rundll32.exe',
        ['url.dll,FileProtocolHandler', raw],
        mode: ProcessStartMode.detached,
      );
      return true;
    } catch (e, st) {
      AppLogger.instance.warn(
        'UrlOpener',
        'Failed opening external HTTPS URL',
        e,
        st,
      );
      return false;
    }
  }
}
