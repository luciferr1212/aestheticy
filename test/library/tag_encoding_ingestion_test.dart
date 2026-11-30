import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/tag_reader.dart';
import 'package:aestheticy/library/text/cp1256_table.dart';

class _MapTagReader implements TagReader {
  final Map<String, RawTags> tagsByPath;
  _MapTagReader(this.tagsByPath);

  @override
  FutureOr<RawTags> readTags(String filePath, {bool readCover = true}) {
    return tagsByPath[p.normalize(filePath)] ??
        const RawTags(title: 'Fallback', durationMs: 120000);
  }
}

String _encodeCp1256AsLatin1(String arabic) {
  final unicodeToByte = <int, int>{};
  for (var i = 0; i < kCp1256HighBytes.length; i++) {
    final cp = kCp1256HighBytes[i];
    if (cp != 0xFFFD) unicodeToByte[cp] = 0x80 + i;
  }
  final bytes = <int>[];
  for (final rune in arabic.runes) {
    bytes.add(rune < 0x80 ? rune : unicodeToByte[rune]!);
  }
  return latin1.decode(bytes);
}

void main() {
  group('Tag encoding repair ingestion & identity stability', () {
    late Directory tempDir;
    late Directory musicDir;
    late SqliteLibraryRepository repo;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('qw2c_ingestion_');
      musicDir = Directory(p.join(tempDir.path, 'music'))..createSync();
      repo = SqliteLibraryRepository.openFile(p.join(tempDir.path, 'library.db'));
    });

    tearDown(() async {
      await repo.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'repairs CP1256 tags into library.db while computing track_identity keys from RAW values and preserving aliases/no-split',
      () async {
        final rawTitle = _encodeCp1256AsLatin1('أنت عمري');
        final rawArtist = _encodeCp1256AsLatin1('أم كلثوم');
        final rawAlbum = _encodeCp1256AsLatin1('كوكب الشرق');

        final filePath = p.normalize(p.join(musicDir.path, 'om_kalthoum.mp3'));
        File(filePath).writeAsBytesSync([0xFF, 0xFB, 0x90, 0x00]);

        // Seed user-owned artist alias & no-split rule in userdata.db before scan.
        await repo.mergeArtists(
          'raw_artist_alias_key',
          'umm_kulthum_key',
          targetName: 'Umm Kulthum',
        );
        await repo.addNoSplit('Abd El-Halim & Band');

        final tagReader = _MapTagReader({
          filePath: RawTags(
            title: rawTitle,
            artist: rawArtist,
            album: rawAlbum,
            albumArtist: rawArtist,
            genre: _encodeCp1256AsLatin1('طرب أصيل'),
            durationMs: 240000,
          ),
        });

        // 1. Scan with repairLegacyTagEncoding = true (default).
        final coversDir = Directory(p.join(tempDir.path, 'covers'))..createSync();
        var repairEnabled = true;
        final service = ScanService(
          repository: repo,
          scanner: LibraryScanner(
            repository: repo,
            tagReader: tagReader,
            coversDirectory: coversDir.path,
          ),
          repairLegacyTagEncodingProvider: () => repairEnabled,
        );
        addTearDown(service.dispose);

        await service.addFolder(musicDir.path);

        final tracksRepaired = await repo.listTracks();
        expect(tracksRepaired, hasLength(1));
        final repaired = tracksRepaired.first;
        expect(repaired.title, equals('أنت عمري'));
        expect(repaired.artist, equals('أم كلثوم'));
        expect(repaired.album, equals('كوكب الشرق'));
        expect(repaired.genre, equals('طرب أصيل'));
        expect(repaired.rawTitle, equals(rawTitle));
        expect(repaired.rawArtist, equals(rawArtist));
        expect(repaired.rawAlbum, equals(rawAlbum));
        expect(repaired.hasRepairedTags, isTrue);

        // Verify track_identity uses RAW keys (identical to un-repaired keys).
        final repairedIdentities = await repo.listTrackIdentities();
        expect(repairedIdentities, hasLength(1));
        final idWhileRepaired = repairedIdentities.first;

        // Verify user-owned userdata tables are completely untouched.
        final aliases = await repo.listAliases();
        expect(aliases.any((a) => a.canonicalName == 'Umm Kulthum'), isTrue);
        final noSplits = await repo.listNoSplit();
        expect(
          noSplits.any((n) => n.artistName == 'Abd El-Halim & Band'),
          isTrue,
        );

        // 2. Toggle setting OFF and run forceReindex rescan with no deletions.
        repairEnabled = false;
        await service.rescanAll(forceReindex: true);

        final tracksRaw = await repo.listTracks();
        expect(tracksRaw, hasLength(1));
        final rawTrack = tracksRaw.first;
        expect(rawTrack.title, equals(rawTitle));
        expect(rawTrack.artist, equals(rawArtist));
        expect(rawTrack.album, equals(rawAlbum));
        expect(rawTrack.rawTitle, isNull);
        expect(rawTrack.rawArtist, isNull);
        expect(rawTrack.rawAlbum, isNull);
        expect(rawTrack.hasRepairedTags, isFalse);

        // Reconcile identities with rawTrack -> title_key/artist_key/album_key must match!
        await repo.reconcileTrackIdentities();
        final rawIdentities = await repo.listTrackIdentities();
        expect(rawIdentities, hasLength(1));
        final idWhileRaw = rawIdentities.first;

        expect(idWhileRepaired.uid, equals(idWhileRaw.uid));
        expect(idWhileRepaired.titleKey, equals(idWhileRaw.titleKey));
        expect(idWhileRepaired.artistKey, equals(idWhileRaw.artistKey));
        expect(idWhileRepaired.albumKey, equals(idWhileRaw.albumKey));
      },
    );
  });
}
