/// Abstract OS wrapper for opening trusted HTTPS URLs in the user's browser.
library;

/// Platform service that opens external HTTPS URLs in the default browser.
abstract class UrlOpener {
  /// Opens [uri] in the system browser. Only `https://` URIs are accepted.
  ///
  /// Returns `true` if the OS accepted the launch request, or `false` on
  /// validation/launch failure.
  Future<bool> openUrl(Uri uri);
}
