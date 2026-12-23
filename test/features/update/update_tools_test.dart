import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/features/update/update_signing_cli.dart';
import 'package:aestheticy/features/update/update_verifier.dart';

void main() {
  group('Update signing CLI tools', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_upd_tools_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('gen_update_key prints two distinct 32-byte base64 values and writes no file', () async {
      final prevCwd = Directory.current;
      Directory.current = tempDir;
      addTearDown(() => Directory.current = prevCwd);

      final out = StringBuffer();
      final code = await runGenUpdateKey(stdoutSink: out);

      expect(code, 0);
      expect(tempDir.listSync(), isEmpty);

      final text = out.toString();
      expect(text, contains('UPDATE_SIGNING_KEY'));
      expect(text, contains('WARNING'));

      final pubMatch = RegExp(r'^PUBLIC_KEY_BASE64:\s*(\S+)$', multiLine: true)
          .firstMatch(text);
      final privMatch = RegExp(r'^PRIVATE_SEED_BASE64:\s*(\S+)$', multiLine: true)
          .firstMatch(text);
      expect(pubMatch, isNotNull);
      expect(privMatch, isNotNull);

      final pubStr = pubMatch!.group(1)!;
      final privStr = privMatch!.group(1)!;
      expect(pubStr, isNot(equals(privStr)));
      expect(base64.decode(pubStr), hasLength(kEd25519PublicKeyLength));
      expect(base64.decode(privStr), hasLength(kEd25519PrivateSeedLength));
    });

    test('round-trip sign -> verify succeeds and tamper causes verify to fail', () async {
      // Generate throwaway keypair in memory.
      final keyOut = StringBuffer();
      expect(await runGenUpdateKey(stdoutSink: keyOut), 0);
      final pubKey = RegExp(r'^PUBLIC_KEY_BASE64:\s*(\S+)$', multiLine: true)
          .firstMatch(keyOut.toString())!
          .group(1)!;
      final privSeed = RegExp(r'^PRIVATE_SEED_BASE64:\s*(\S+)$', multiLine: true)
          .firstMatch(keyOut.toString())!
          .group(1)!;

      final manifestFile = File(p.join(tempDir.path, 'latest.json'));
      await manifestFile.writeAsString('{"schema":1,"version":"0.9.1"}\n');

      final signOut = StringBuffer();
      final signErr = StringBuffer();
      final signCode = await runSignUpdateManifest(
        [manifestFile.path],
        environment: {kUpdateSigningKeyEnvVar: privSeed},
        stdoutSink: signOut,
        stderrSink: signErr,
      );
      expect(signCode, 0);
      expect(signErr.toString(), isEmpty);
      // Never echo the private seed!
      expect(signOut.toString(), isNot(contains(privSeed)));

      final sigFile = File('${manifestFile.path}.sig');
      expect(sigFile.existsSync(), isTrue);

      // Verify succeeds with matching public key.
      final verifyOut = StringBuffer();
      final verifyErr = StringBuffer();
      final verifyCode = await runVerifyUpdateManifest(
        [manifestFile.path, sigFile.path, pubKey],
        stdoutSink: verifyOut,
        stderrSink: verifyErr,
      );
      expect(verifyCode, 0);
      expect(verifyOut.toString(), contains('VERIFY OK'));
      expect(verifyErr.toString(), isEmpty);

      // Flip 1 byte in manifest -> verify fails non-zero.
      final bytes = await manifestFile.readAsBytes();
      bytes[0] ^= 0x01;
      await manifestFile.writeAsBytes(bytes);

      final tamperOut = StringBuffer();
      final tamperErr = StringBuffer();
      final tamperCode = await runVerifyUpdateManifest(
        [manifestFile.path, sigFile.path, pubKey],
        stdoutSink: tamperOut,
        stderrSink: tamperErr,
      );
      expect(tamperCode, isNonZero);
      expect(tamperErr.toString(), contains('VERIFY FAILED'));
    });

    test('sign fails non-zero on missing or invalid env var and never echoes secret', () async {
      final manifestFile = File(p.join(tempDir.path, 'latest.json'))
        ..writeAsStringSync('{"schema":1}');

      // Missing env var
      final err1 = StringBuffer();
      final code1 = await runSignUpdateManifest(
        [manifestFile.path],
        environment: const {},
        stdoutSink: StringBuffer(),
        stderrSink: err1,
      );
      expect(code1, isNonZero);
      expect(err1.toString(), contains(kUpdateSigningKeyEnvVar));
      expect(File('${manifestFile.path}.sig').existsSync(), isFalse);

      // Invalid env var (not 32 bytes)
      const bogusSecret = 'super_secret_invalid_value_not_32_bytes';
      final err2 = StringBuffer();
      final code2 = await runSignUpdateManifest(
        [manifestFile.path],
        environment: const {kUpdateSigningKeyEnvVar: bogusSecret},
        stdoutSink: StringBuffer(),
        stderrSink: err2,
      );
      expect(code2, isNonZero);
      expect(err2.toString(), isNot(contains(bogusSecret)));
      expect(File('${manifestFile.path}.sig').existsSync(), isFalse);
    });

    test('tool scripts and shared signing modules stay pure Dart (no Flutter imports)', () {
      const pureDartFiles = [
        'tool/gen_update_key.dart',
        'tool/sign_update_manifest.dart',
        'tool/verify_update_manifest.dart',
        'lib/features/update/update_signing_cli.dart',
        'lib/features/update/update_verifier.dart',
        'lib/features/update/update_manifest.dart',
        'lib/features/update/update_config.dart',
        'lib/features/update/update_public_key.dart',
        'lib/features/update/app_version_value.dart',
      ];
      for (final path in pureDartFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final source = file.readAsStringSync();
        expect(
          source,
          isNot(contains('package:flutter/')),
          reason: '$path must not import Flutter so dart run works cleanly',
        );
        expect(
          source,
          isNot(contains('package:package_info_plus/')),
          reason: '$path must not import package_info_plus',
        );
      }
    });
  });
}
