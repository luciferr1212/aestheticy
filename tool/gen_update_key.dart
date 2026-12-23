import 'dart:io';

import 'package:aestheticy/features/update/update_signing_cli.dart';

/// Generates a fresh Ed25519 keypair using a CSPRNG and prints to STDOUT ONLY.
/// Never writes any file.
Future<void> main(List<String> args) async {
  exitCode = await runGenUpdateKey(stdoutSink: stdout);
}
