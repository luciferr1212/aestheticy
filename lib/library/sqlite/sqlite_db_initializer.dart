import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/library/album_identity.dart';
import 'package:aestheticy/library/file_path_utils.dart';
import 'package:aestheticy/library/migrations.dart';
import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/sqlite/userdata_migrator.dart';
import 'package:aestheticy/library/text_normalizer.dart';

/// Applies schema migrations and registers custom SQLite scalar functions.
class SqliteDbInitializer {
  const SqliteDbInitializer._();

  /// Returns whether `userdata` is already attached on [db].
  static bool hasAttachedUserData(Database db) {
    final rows = db.select('PRAGMA database_list;');
    for (final row in rows) {
      if (row['name'] == 'userdata') return true;
    }
    return false;
  }

  /// Registers custom SQLite scalar functions on [db].
  static void registerFunctions(Database db) {
    db.createFunction(
      functionName: 'normalize_text',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      directOnly: false,
      function: (args) {
        final val = args[0];
        if (val == null) return '';
        return TextNormalizer.normalize(val.toString());
      },
    );
    db.createFunction(
      functionName: 'normalize_search_text',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      directOnly: false,
      function: (args) {
        final val = args[0];
        if (val == null) return '';
        return TextNormalizer.normalizeForSearch(val.toString());
      },
    );
    db.createFunction(
      functionName: 'sort_key',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      directOnly: false,
      function: (args) {
        final val = args[0];
        if (val == null) return '';
        return SortKey.compute(val.toString());
      },
    );
    db.createFunction(
      functionName: 'sort_key',
      argumentCount: const AllowedArgumentCount(3),
      deterministic: true,
      directOnly: false,
      function: (args) {
        final val = args[0];
        if (val == null) return '';
        final rawIgnore = args[1];
        final ignoreArticles = switch (rawIgnore) {
          final int v => v != 0,
          final bool v => v,
          _ => true,
        };
        final scriptOrder = SortScriptOrder.fromName(args[2]?.toString());
        return SortKey.compute(
          val.toString(),
          ignoreLeadingArticles: ignoreArticles,
          scriptOrder: scriptOrder,
        );
      },
    );
    db.createFunction(
      functionName: 'file_format',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      directOnly: false,
      function: (args) {
        final val = args[0];
        if (val == null) return '';
        final ext = p.extension(val.toString()).toLowerCase();
        return ext.startsWith('.') ? ext.substring(1) : ext;
      },
    );
    db.createFunction(
      functionName: 'album_identity_key',
      argumentCount: const AllowedArgumentCount(4),
      deterministic: true,
      directOnly: false,
      function: (args) {
        return AlbumIdentity.key(
          album: args[0]?.toString(),
          albumArtist: args[1]?.toString(),
          artist: args[2]?.toString(),
          trackPath: args[3]?.toString(),
        );
      },
    );
    db.createFunction(
      functionName: 'normalize_file_path',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      directOnly: false,
      function: (args) {
        final val = args[0];
        if (val == null) return '';
        return FilePathUtils.canonicalKey(val.toString());
      },
    );
  }

  /// Initializes [db] with migrations and custom SQLite functions.
  static void init(
    Database db, {
    bool attachMemoryUserData = false,
    bool applyUserDataSchema = true,
    void Function(int fromVersion, int toVersion)? onBeforeUserDataUpgrade,
  }) {
    if (attachMemoryUserData && !hasAttachedUserData(db)) {
      db.execute("ATTACH DATABASE ':memory:' AS userdata;");
    }
    SchemaMigrator.apply(db);
    if (applyUserDataSchema && hasAttachedUserData(db)) {
      UserDataMigrator.apply(db, onBeforeUpgrade: onBeforeUserDataUpgrade);
    }
    registerFunctions(db);
  }
}
