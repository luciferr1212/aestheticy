import 'package:flutter/widgets.dart';

import '../../features/library/tracks/tracks_models.dart';
import '../theme/v2_theme_id.dart';
import 'v2_albums_gallery_preview.dart';
import 'v2_artists_gallery_preview.dart';
import 'v2_components_gallery.dart';
import 'v2_shell_gallery.dart';
import 'v2_tracks_gallery_preview.dart';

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
  V2GalleryEntry(
    id: 'tracks',
    titleKey: 'v2Gallery.entry.tracks',
    descriptionKey: 'v2Gallery.entry.tracksDesc',
    builder: (_, themeId, language) => V2TracksGalleryPreview(
      mode: TracksScreenMode.libraryTracks,
      initialTheme: themeId,
      language: language,
    ),
  ),
  V2GalleryEntry(
    id: 'favourites',
    titleKey: 'v2Gallery.entry.favourites',
    descriptionKey: 'v2Gallery.entry.favouritesDesc',
    builder: (_, themeId, language) => V2TracksGalleryPreview(
      mode: TracksScreenMode.favourites,
      initialTheme: themeId,
      language: language,
    ),
  ),
  V2GalleryEntry(
    id: 'albums',
    titleKey: 'v2Gallery.entry.albums',
    descriptionKey: 'v2Gallery.entry.albumsDesc',
    builder: (_, themeId, language) => V2AlbumsGalleryPreview(
      initialTheme: themeId,
      language: language,
    ),
  ),
  V2GalleryEntry(
    id: 'album-detail',
    titleKey: 'v2Gallery.entry.albumDetail',
    descriptionKey: 'v2Gallery.entry.albumDetailDesc',
    builder: (_, themeId, language) => V2AlbumDetailGalleryPreview(
      initialTheme: themeId,
      language: language,
    ),
  ),
  V2GalleryEntry(
    id: 'artists',
    titleKey: 'v2Gallery.entry.artists',
    descriptionKey: 'v2Gallery.entry.artistsDesc',
    builder: (_, themeId, language) => V2ArtistsGalleryPreview(
      initialTheme: themeId,
      language: language,
    ),
  ),
  V2GalleryEntry(
    id: 'artist-detail',
    titleKey: 'v2Gallery.entry.artistDetail',
    descriptionKey: 'v2Gallery.entry.artistDetailDesc',
    builder: (_, themeId, language) => V2ArtistDetailGalleryPreview(
      initialTheme: themeId,
      language: language,
    ),
  ),
]);
