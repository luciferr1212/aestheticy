import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/features/wrapped/recap.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

void main() {
  group('ShellDestination & ShellSidePanelTab', () {
    test('ShellDestination matches legacy AppDestination 1:1', () {
      expect(
        ShellDestination.values.map((e) => e.name).toList(),
        equals(AppDestination.values.map((e) => e.name).toList()),
      );
    });

    test('ShellSidePanelTab maps queue, lyrics, eq with queue fallback', () {
      expect(ShellSidePanelTab.fromName('queue'), ShellSidePanelTab.queue);
      expect(ShellSidePanelTab.fromName('lyrics'), ShellSidePanelTab.lyrics);
      expect(ShellSidePanelTab.fromName('eq'), ShellSidePanelTab.eq);
      expect(ShellSidePanelTab.fromName('unknown'), ShellSidePanelTab.queue);
      expect(ShellSidePanelTab.fromName(null), ShellSidePanelTab.queue);

      expect(ShellSidePanelTab.queue.persistedName, 'queue');
      expect(ShellSidePanelTab.lyrics.persistedName, 'lyrics');
      expect(ShellSidePanelTab.eq.persistedName, 'eq');
    });
  });

  group('ShellController navigation & history rules', () {
    test('defaults to home with empty back/forward history', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      expect(controller.current, ShellDestination.home);
      expect(controller.previousDestination, isNull);
      expect(controller.canGoBack, isFalse);
      expect(controller.canGoForward, isFalse);
      expect(controller.history.length, 1);
      expect(controller.goBack(), isFalse);
      expect(controller.goForward(), isFalse);
    });

    test('destination switching updates current, previous, and back/forward', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      var notifications = 0;
      controller.addListener(() => notifications++);

      controller.navigateTo(ShellDestination.albums);
      expect(controller.current, ShellDestination.albums);
      expect(controller.previousDestination, ShellDestination.home);
      expect(controller.canGoBack, isTrue);
      expect(controller.canGoForward, isFalse);
      expect(notifications, 1);

      // Duplicate push to current destination is a no-op
      controller.navigateTo(ShellDestination.albums);
      expect(controller.history.length, 2);
      expect(notifications, 1);

      controller.navigateTo(ShellDestination.tracks);
      expect(controller.current, ShellDestination.tracks);
      expect(controller.previousDestination, ShellDestination.albums);
      expect(controller.history.length, 3);

      // Go back -> albums
      expect(controller.goBack(), isTrue);
      expect(controller.current, ShellDestination.albums);
      expect(controller.canGoForward, isTrue);

      // Go forward -> tracks
      expect(controller.goForward(), isTrue);
      expect(controller.current, ShellDestination.tracks);
      expect(controller.canGoForward, isFalse);

      // Go back, then push a new branch drops forward stack
      expect(controller.goBack(), isTrue);
      controller.navigateTo(ShellDestination.artists);
      expect(controller.current, ShellDestination.artists);
      expect(controller.canGoForward, isFalse);
      expect(
        controller.history.map((e) => e.destination).toList(),
        [
          ShellDestination.home,
          ShellDestination.albums,
          ShellDestination.artists,
        ],
      );
    });

    test('pushing previous destination acts as toggle-back (goBack)', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      controller.navigateTo(ShellDestination.albums);
      controller.navigateTo(ShellDestination.settings);
      expect(controller.historyIndex, 2);

      // Navigating to previous entry pops back instead of duplicating
      controller.navigateTo(ShellDestination.albums);
      expect(controller.current, ShellDestination.albums);
      expect(controller.historyIndex, 1);
      expect(controller.canGoForward, isTrue);
    });

    test('history caps at kMaxHistory (50) entries', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      final cycle = [
        ShellDestination.albums,
        ShellDestination.artists,
        ShellDestination.tracks,
        ShellDestination.playlists,
      ];
      for (var i = 0; i < 65; i++) {
        controller.navigateTo(cycle[i % cycle.length]);
      }

      expect(controller.history.length, ShellController.kMaxHistory);
      expect(controller.historyIndex, ShellController.kMaxHistory - 1);
    });

    test('detail arguments disambiguate same-destination entries', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      const albumA = AlbumSummary(
        album: 'Greatest Hits',
        albumArtist: 'Artist A',
        trackCount: 10,
        identityKey: 'greatest hits::artist a',
      );
      const albumB = AlbumSummary(
        album: 'Greatest Hits',
        albumArtist: 'Artist B',
        trackCount: 12,
        identityKey: 'greatest hits::artist b',
      );

      controller.openAlbumDetail('Greatest Hits', album: albumA);
      expect(controller.selectedAlbum, albumA);

      controller.openAlbumDetail('Greatest Hits', album: albumB);
      expect(controller.selectedAlbum, albumB);
      expect(controller.history.length, 3);

      controller.openWrapped(
        kind: RecapPeriodKind.monthly,
        year: 2026,
        month: 11,
      );
      controller.openWrapped(
        kind: RecapPeriodKind.monthly,
        year: 2026,
        month: 12,
      );
      expect(controller.currentEntry.wrappedMonth, 12);
      expect(controller.history.length, 5);
    });

    test('captures viewState before navigating and handles toggleFullScreen/Esc', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      controller.onCaptureViewState = (state) {
        state['scrollOffset'] = 240.0;
      };

      controller.openAlbums();
      expect(controller.history.first.viewState['scrollOffset'], 240.0);

      controller.toggleFullScreen();
      expect(controller.current, ShellDestination.fullScreen);
      expect(controller.handleEscape(), isTrue);
      expect(controller.current, ShellDestination.albums);

      // Esc does nothing on regular library destinations when search is closed
      expect(controller.handleEscape(), isFalse);
    });
  });

  group('ShellController settings persistence (compact & side panel)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_shell_ctrl_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('compact toggle reads and persists via SettingsStore.sidebarCompact', () async {
      final store = SettingsStore(directory: tempDir);
      await store.init();
      addTearDown(store.dispose);

      final controller = ShellController(settingsStore: store);
      addTearDown(controller.dispose);

      expect(controller.sidebarCompact, isFalse);
      expect(store.settings.sidebarCompact, isFalse);

      controller.toggleSidebarCompact();
      expect(controller.sidebarCompact, isTrue);
      expect(store.settings.sidebarCompact, isTrue);

      await store.flush();

      // Reload from disk in a fresh store & controller
      final store2 = SettingsStore(directory: tempDir);
      await store2.init();
      addTearDown(store2.dispose);
      final controller2 = ShellController(settingsStore: store2);
      addTearDown(controller2.dispose);

      expect(controller2.sidebarCompact, isTrue);

      // External SettingsStore mutation syncs back to ShellController
      store2.update((s) => s.copyWith(sidebarCompact: false));
      expect(controller2.sidebarCompact, isFalse);
    });

    test('docked side panel supports queue, lyrics, and eq with persistence', () async {
      final store = SettingsStore(directory: tempDir);
      await store.init();
      addTearDown(store.dispose);

      final controller = ShellController(settingsStore: store);
      addTearDown(controller.dispose);

      expect(controller.sidePanelOpen, isFalse);
      expect(controller.sidePanelTab, ShellSidePanelTab.queue);

      controller.openSidePanel(tab: ShellSidePanelTab.lyrics);
      expect(controller.sidePanelOpen, isTrue);
      expect(controller.sidePanelTab, ShellSidePanelTab.lyrics);
      expect(store.settings.sidePanelOpen, isTrue);
      expect(store.settings.sidePanelTab, 'lyrics');

      controller.setSidePanelTab(ShellSidePanelTab.eq);
      expect(controller.sidePanelOpen, isTrue);
      expect(controller.sidePanelTab, ShellSidePanelTab.eq);
      expect(store.settings.sidePanelTab, 'eq');

      await store.flush();

      final store2 = SettingsStore(directory: tempDir);
      await store2.init();
      addTearDown(store2.dispose);
      final controller2 = ShellController(settingsStore: store2);
      addTearDown(controller2.dispose);

      expect(controller2.sidePanelOpen, isTrue);
      expect(controller2.sidePanelTab, ShellSidePanelTab.eq);

      // Toggle same tab closes; toggle different tab opens on that tab
      controller2.toggleSidePanelTab(ShellSidePanelTab.eq);
      expect(controller2.sidePanelOpen, isFalse);
      expect(controller2.sidePanelTab, ShellSidePanelTab.eq);

      controller2.toggleSidePanelTab(ShellSidePanelTab.queue);
      expect(controller2.sidePanelOpen, isTrue);
      expect(controller2.sidePanelTab, ShellSidePanelTab.queue);

      // Destination guard blocks toggle on fullScreen/nowPlaying/lyrics
      controller2.openFullScreen();
      controller2.toggleSidePanelTab(
        ShellSidePanelTab.lyrics,
        respectDestinationGuard: true,
      );
      expect(controller2.sidePanelTab, ShellSidePanelTab.queue);

      // AppSettings JSON fallback still works for bogus tab values
      final fallback = AppSettings.fromJson(const {'sidePanelTab': 'bogus'});
      expect(fallback.sidePanelTab, 'queue');
    });
  });

  group('ShellController search overlay toggle', () {
    test('open, close, toggle, and Escape close search overlay', () {
      final controller = ShellController();
      addTearDown(controller.dispose);

      expect(controller.isSearchOpen, isFalse);

      controller.toggleSearch();
      expect(controller.isSearchOpen, isTrue);

      // Escape closes search before popping destination
      controller.openFullScreen();
      expect(controller.handleEscape(), isTrue);
      expect(controller.isSearchOpen, isFalse);
      expect(controller.current, ShellDestination.fullScreen);

      controller.openSearch();
      expect(controller.isSearchOpen, isTrue);
      controller.closeSearch();
      expect(controller.isSearchOpen, isFalse);
    });
  });
}
