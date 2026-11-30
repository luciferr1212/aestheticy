# ADR 0014: Legacy Tag Encoding Repair and Entry-Scoped Stop After Current Track

- **Status:** Accepted
- **Date:** 2026-11-30
- **Task:** QW2c + S1

## Context

1. **Garbled Legacy Tags (QW2c):** Many Arabic audio files carry ID3v1 or ID3v2 ISO-8859-1 / CP1252-decoded Windows-1256 byte sequences (e.g. `"ãÍãÏ ÚÈÏ ÇáæåÇÈ"` for `"محمد عبد الوهاب"`) or UTF-8 mojibake (`"CafÃ© CrÃ¨me"`). `AudioMetadataTagReader` (`audio_metadata_reader: 1.8.1`) hands over already-decoded Dart `String` values rather than raw tag bytes, and audio files on disk are strictly read-only.
2. **Stop After Current Track (S1):** Listeners need a one-shot "Stop after this track" action that halts cleanly when the active track finishes without affecting existing queue state across restarts, without preloading/gapless-bleeding into the next track, and without recording the finished track as skipped or stopped in `play_events`.

## Decisions

### 1. Pure-Dart `TagEncodingRepair` & Raw Identity Key Preservation (`library.db` v6)
- Added pure-Dart `TagEncodingRepair.tryRepair` (`lib/library/text/tag_encoding_repair.dart`, zero I/O, zero `catch` clauses) backed by `kCp1256HighBytes` (`lib/library/text/cp1256_table.dart`, untouched 128-entry codec table).
- **Candidate & repair rules:** Accept inputs whose every rune maps to `0x00..0xFF` or the Windows-1252 `0x80..0x9F` printable map with at least 3 high bytes (`>= 0x80`). Attempt strict RFC 3629 UTF-8 decoding first (producing non-ASCII text distinct from raw), then CP1256 mapping requiring zero `0xFFFD` undefined bytes, `>= 70%` Arabic characters (`U+0600..U+06FF`) among non-ASCII non-whitespace output, and consecutive high-byte / ASCII-ratio guards so Western European titles (French/German/Spanish/Turkish/`Beyoncé`/`Mötley Crüe`), genuine Unicode Arabic, and Japanese always return `RepairKind.none`.
- **Ingestion & raw identity stability:** Applied on library ingestion (`LibraryScanner.scan`, `ScanService`) controlled by `AppSettings.repairLegacyTagEncoding` (default `true`, `SettingsStore` v4 -> v5). Bumped `kLibrarySchemaVersion = 6` adding nullable `raw_title`, `raw_artist`, and `raw_album` columns to `main.tracks` (`userdata.db` schema untouched). `SqliteIdentityStore` computes `track_identity` (`title_key`, `artist_key`, `album_key`) from `COALESCE(raw_title, title)` / `COALESCE(raw_artist, artist)` / `COALESCE(raw_album, album)` so move/rename relinking stays invariant when the setting toggles, and read-only `"Repaired"` badges in Now Playing can display the original raw tag.
- **User-owned artist rules preserved:** `artist_aliases` and `artist_no_split` reside in `userdata.db` and are never modified or re-keyed; rebuildable `track_artists` in `library.db` tracks the active stored `tracks.artist`. Toggling the setting in Settings -> Library prompts `"Rescan library to apply?"` and runs `ScanService.rescanAll(forceReindex: true)` with zero file or DB deletions.

### 2. Entry-Scoped `stopAfterCurrent` & Gapless Suppression
- Stored `int? _stopAfterEntryId` (tied to `QueueEntry.id`, not a plain boolean) in `PlaybackController`, with `stopAfterStream`, `isStopAfterCurrentArmed`, `isStopAfterArmedFor(int entryId)`, `setStopAfterCurrent(bool)`, and `toggleStopAfterCurrent()`. Never persisted in `SessionSaver`/`SavedSession`.
- **Preload cancellation & last-second race mitigation:** `PlaybackGaplessPreloader.preloadNext` suppresses preloading while armed; arming calls `engine.preloadNext(null)` (removing any prefetched next entry from `mpv_audio_kit` and disabling `prefetch-playlist`), and disarming re-runs `preloadNext()`. Even if arming races with an already-triggered EOF in `mpv_audio_kit`, `_autoAdvance` opens the next entry (if any) via `engine.open(next, autoPlay: false)`, which replaces `mpv`'s playlist in a paused `0:00` state so audio cannot bleed into the next track while leaving Play ready to resume it.
- **Last entry, Repeat-one, History & Coexistence:** On natural completion of the armed entry (after `PlaybackState.completed` lets `PlayRecorder` finalize `ended_reason = 'completed'`), Repeat-one is overridden for that single end; if another track follows, the cursor advances and loads paused; on the last queue entry, existing end-of-queue `engine.stop()` behavior runs. Manual track skips, track switches, queue replacements, removing the armed entry, and `stop()` clear the flag automatically. Note: `SleepInhibitor` only prevents OS display/system sleep; no playback sleep timer exists to interact with.
- **Controls & Shortcut:** Exposed via `QueueRowMenu` (current row only) + row stop badge, `NowPlayingView` overflow menu + top-bar indicator, bottom-bar indicator, mini-player read-only indicator, and global shortcut `Ctrl + Shift + S` (`AppShortcutId.stopAfterCurrent` in `app_shortcuts.dart`, listed in `ShortcutsCheatSheetDialog`).

## Consequences
- `library.db` is now at schema v6 (rebuildable); `SettingsStore` is now at schema v5; `userdata.db` remains at schema v4.
- Audio files on disk are never opened for writing.
- Existing `artist_aliases` and `artist_no_split` entries remain preserved intact across encoding-repair toggles.
