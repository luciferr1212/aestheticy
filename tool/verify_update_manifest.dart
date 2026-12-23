import 'dart:io';

import 'package:aestheticy/features/update/update_signing_cli.dart';

/// Verifies `<manifest.json>` against `<manifest.json.sig>` using the supplied
/// public key or the embedded key in `lib/features/update/update_public_key.dart`.
Future<void> main(List<String> args) async {
  exitCode = await runVerifyUpdateManifest(
    args,
    stdoutSink: stdout,
    stderrSink: stderr,
  );
}
