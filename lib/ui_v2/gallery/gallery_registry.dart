import 'package:flutter/widgets.dart';

import '../theme/v2_theme_id.dart';
import 'v2_components_gallery.dart';
import 'v2_shell_gallery.dart';

/// Builder signature for a registered UI v2 gallery page.
typedef V2GalleryBuilder = Widget Function(
  BuildContext context,
  V2ThemeId themeId,
  String language,
);

/// Single entry in the standalone UI v2 gallery registry.
class V2GalleryEntry {
  /// Stable identifier for selection and widget keys.
  final String id;

  /// `AppStrings` key for the gallery display title.
  final String titleKey;

  /// `AppStrings` key for the short summary shown on the gallery home page.
  final String descriptionKey;

  /// Builds the gallery widget for the active [V2ThemeId] and language code.
  final V2GalleryBuilder builder;

  /// Creates a [V2GalleryEntry].
  const V2GalleryEntry({
    required this.id,
    required this.titleKey,
    required this.descriptionKey,
    required this.builder,
  });
}

/// Central list of galleries exposed by `lib/main_v2_gallery.dart`.
///
/// Future screen galleries only append one entry to this list.
final List<V2GalleryEntry> kV2GalleryEntries = List<V2GalleryEntry>.unmodifiable([
  V2GalleryEntry(
    id: 'components',
    titleKey: 'v2Gallery.entry.components',
    descriptionKey: 'v2Gallery.entry.componentsDesc',
    builder: (_, themeId, language) => V2ComponentsGallery(
      initialTheme: themeId,
      initialLanguage: language,
    ),
  ),
  V2GalleryEntry(
    id: 'shell',
    titleKey: 'v2Gallery.entry.shell',
    descriptionKey: 'v2Gallery.entry.shellDesc',
    builder: (_, themeId, language) => V2ShellGallery(
      initialTheme: themeId,
      initialLanguage: language,
    ),
  ),
]);
