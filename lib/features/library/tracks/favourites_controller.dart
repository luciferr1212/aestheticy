import '../../collections/user_collections.dart';
import 'tracks_controller.dart';
import 'tracks_models.dart';

/// Thin controller for the UI v2 Favourites screen reusing [TracksController]
/// with [TracksScreenMode.favourites] backed by [UserCollections.favoriteTracks].
class FavouritesController extends TracksController {
  /// Localization key for the empty-favourites heading.
  static const String emptyTitleKey = 'favorites.empty';

  /// Localization key for the empty-favourites description.
  static const String emptyDescriptionKey = 'favorites.emptyDescription';

  /// Creates a [FavouritesController].
  FavouritesController({
    super.repository,
    required UserCollections collections,
    required super.playbackController,
    required super.settingsStore,
    super.dataCache,
    super.folderAvailability,
    super.isTrackUnavailable,
  }) : super(
          mode: TracksScreenMode.favourites,
          collections: collections,
          autoLoad: false,
        );

  /// Whether there are zero favourite tracks.
  bool get isEmpty => trackCount == 0;
}
