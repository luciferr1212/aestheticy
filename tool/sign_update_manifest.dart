import 'dart:io';

import 'package:aestheticy/features/update/update_signing_cli.dart';

/// Signs `<manifest.json>` using `UPDATE_SIGNING_KEY` from the environment and
/// writes `<manifest.json>.sig`.
Future<void> main(List<String> args) async {
  exitCode = await runSignUpdateManifest(
    args,
    environment: Platform.environment,
    stdoutSink: stdout,
    stderrSink: stderr,
  );
}
