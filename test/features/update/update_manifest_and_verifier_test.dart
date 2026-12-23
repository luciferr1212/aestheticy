import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/update/app_version_value.dart';
import 'package:aestheticy/features/update/update_config.dart';
import 'package:aestheticy/features/update/update_public_key.dart';
import 'package:aestheticy/features/update/update_verifier.dart';

Map<String, Object?> _validManifestMap({
  String owner = 'mido-test',
  int schema = 1,
  String version = '0.9.1',
  int build = 2,
  String releasedAt = '2026-12-20T10:00:00Z',
  String notes = 'Calm improvements and fixes.',
  String? pageUrl,
  String? installerUrl,
  String sha256 =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  int size = 123456789,
  Map<String, Object?> extra = const {},
}) {
  return {
    'schema': schema,
    'version': version,
    'build': build,
    'releasedAt': releasedAt,
    'notes': notes,
    'pageUrl': pageUrl ??
        'https://github.com/$owner/aestheticy-releases/releases/tag/v$version',
    'installer': {
      'url': installerUrl ??
          'https://github.com/$owner/aestheticy-releases/releases/download/v$version/Aestheticy-Setup-$version.exe',
      'sha256': sha256,
      'size': size,
    },
    ...extra,
  };
}

void main() {
  group('UpdateConfig defaults and URL derivation', () {
    test('production defaults are configured', () {
   expect(kUpdateReleasesOwner, equals('luciferr1212'));
   expect(kUpdatePublicKeyBase64.trim(), isNotEmpty);
   expect(kUpdatePublicKeyBase64, isNot(equals('REPLACE_ME')));
   expect(kUpdateReleasesRepo, equals('aestheticy-releases'));
   expect(kUpdateConfigured, isTrue);
   expect(UpdateConfig.production.isConfigured, isTrue);

   const unconfigured = UpdateConfig(
     owner: 'REPLACE_ME',
     publicKeyBase64: 'REPLACE_ME',
   );
   expect(unconfigured.isConfigured, isFalse);
 });

    test('configured owner and key derive fixed GitHub release URLs', () {
      const cfg = UpdateConfig(
        owner: 'mido-test',
        publicKeyBase64: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
      );
      expect(cfg.isConfigured, isTrue);
      expect(
        cfg.manifestUri.toString(),
        'https://github.com/mido-test/aestheticy-releases/releases/latest/download/latest.json',
      );
      expect(
        cfg.signatureUri.toString(),
        'https://github.com/mido-test/aestheticy-releases/releases/latest/download/latest.json.sig',
      );
    });

    test('rejects empty, placeholder, or unsafe owner/key values', () {
      expect(
        const UpdateConfig(owner: '', publicKeyBase64: 'abc').isConfigured,
        isFalse,
      );
      expect(
        const UpdateConfig(owner: 'mido', publicKeyBase64: '').isConfigured,
        isFalse,
      );
      expect(
        const UpdateConfig(owner: 'mido/evil', publicKeyBase64: 'abc')
            .isConfigured,
        isFalse,
      );
    });
  });

  group('UpdateVerifier & UpdateManifest (runtime throwaway keypair)', () {
    late UpdateVerifier verifier;
    late GeneratedUpdateKeyPair keyPair;
    late UpdateConfig config;

    setUp(() async {
      verifier = UpdateVerifier();
      keyPair = await verifier.generateKeyPair();
      config = UpdateConfig(
        owner: 'mido-test',
        publicKeyBase64: keyPair.publicKeyBase64,
      );
    });

    Future<(Uint8List, String)> signMap(Map<String, Object?> map) async {
      final raw = Uint8List.fromList(utf8.encode(jsonEncode(map)));
      final sig = await verifier.signRawBytes(
        manifestBytes: raw,
        privateSeedBase64: keyPair.privateSeedBase64,
      );
      return (raw, sig);
    }

    test('valid signed manifest verifies and parses, ignoring unknown extra fields', () async {
      final (raw, sig) = await signMap(
        _validManifestMap(
          extra: const {'futureField': 'ignored', 'nested': {'a': 1}},
        ),
      );

      final result = await verifier.verifyAndParse(
        manifestBytes: raw,
        signatureBase64: '$sig\n',
        config: config,
      );

      expect(result, isA<VerifiedManifestOk>());
      final manifest = (result as VerifiedManifestOk).manifest;
      expect(manifest.schema, 1);
      expect(manifest.version, '0.9.1');
      expect(manifest.build, 2);
      expect(manifest.appVersion, AppVersion.parse('0.9.1+2'));
      expect(manifest.installer.size, 123456789);
      expect(manifest.notes, 'Calm improvements and fixes.');
    });

    test('1 flipped byte in manifest fails verification before parsing', () async {
      final (raw, sig) = await signMap(_validManifestMap());
      final tampered = Uint8List.fromList(raw);
      tampered[tampered.length ~/ 2] ^= 0x01;

      final result = await verifier.verifyAndParse(
        manifestBytes: tampered,
        signatureBase64: sig,
        config: config,
      );

      expect(result, isA<VerifiedManifestFailed>());
      expect(
        (result as VerifiedManifestFailed).kind,
        UpdateVerificationFailureKind.signatureMismatch,
      );
    });

    test('wrong public key fails verification', () async {
      final otherKeyPair = await verifier.generateKeyPair();
      final wrongConfig = UpdateConfig(
        owner: 'mido-test',
        publicKeyBase64: otherKeyPair.publicKeyBase64,
      );
      final (raw, sig) = await signMap(_validManifestMap());

      final result = await verifier.verifyAndParse(
        manifestBytes: raw,
        signatureBase64: sig,
        config: wrongConfig,
      );

      expect(result, isA<VerifiedManifestFailed>());
      expect(
        (result as VerifiedManifestFailed).kind,
        UpdateVerificationFailureKind.signatureMismatch,
      );
    });

    test('truncated, oversized, or garbage signature fails verification', () async {
      final (raw, sig) = await signMap(_validManifestMap());
      final shortSig = base64.encode(Uint8List(63));
      final longSig = base64.encode(Uint8List(65));

      for (final badSig in ['', 'not-valid-base64!!!', shortSig, longSig, sig.substring(0, 10)]) {
        final result = await verifier.verifyAndParse(
          manifestBytes: raw,
          signatureBase64: badSig,
          config: config,
        );
        expect(result, isA<VerifiedManifestFailed>(), reason: 'badSig=$badSig');
        expect(
          (result as VerifiedManifestFailed).kind,
          UpdateVerificationFailureKind.invalidSignature,
        );
      }
    });

    test('invalid public key length is rejected', () async {
      final (raw, sig) = await signMap(_validManifestMap());
      final badConfig = UpdateConfig(
        owner: 'mido-test',
        publicKeyBase64: base64.encode(Uint8List(31)),
      );

      final result = await verifier.verifyAndParse(
        manifestBytes: raw,
        signatureBase64: sig,
        config: badConfig,
      );
      expect(result, isA<VerifiedManifestFailed>());
      expect(
        (result as VerifiedManifestFailed).kind,
        UpdateVerificationFailureKind.invalidPublicKey,
      );
    });

    test('oversized manifest (> 64 KiB) is rejected before verification', () async {
      final oversized = Uint8List(kUpdateMaxManifestBytes + 1);
      final sig = await verifier.signRawBytes(
        manifestBytes: oversized,
        privateSeedBase64: keyPair.privateSeedBase64,
      );

      final result = await verifier.verifyAndParse(
        manifestBytes: oversized,
        signatureBase64: sig,
        config: config,
      );

      expect(result, isA<VerifiedManifestFailed>());
      expect(
        (result as VerifiedManifestFailed).kind,
        UpdateVerificationFailureKind.oversized,
      );
    });

    test('non-allowlisted installer URLs are rejected', () async {
      final badUrls = [
        'http://github.com/mido-test/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe',
        'https://evil.example.com/mido-test/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe',
        'https://github.com/other-owner/aestheticy-releases/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe',
        'https://github.com/mido-test/other-repo/releases/download/v0.9.1/Aestheticy-Setup-0.9.1.exe',
        'https://github.com/mido-test/aestheticy-releases/releases/download/../../evil/repo/a.exe',
        'https://github.com/mido-test/aestheticy-releases/releases/download/',
        'https://github.com/mido-test/aestheticy-releases/releases/download/v0.9.1/a.exe?redirect=evil',
      ];

      for (final badUrl in badUrls) {
        final (raw, sig) = await signMap(_validManifestMap(installerUrl: badUrl));
        final result = await verifier.verifyAndParse(
          manifestBytes: raw,
          signatureBase64: sig,
          config: config,
        );
        expect(result, isA<VerifiedManifestFailed>(), reason: 'url=$badUrl');
        expect(
          (result as VerifiedManifestFailed).kind,
          UpdateVerificationFailureKind.invalidManifest,
        );
      }
    });

    test('bad sha256 format, size bounds, and notes length cap are rejected', () async {
      final badCases = <Map<String, Object?>>[
        // Uppercase hex rejected
        _validManifestMap(
          sha256:
              '0123456789ABCDEF0123456789abcdef0123456789abcdef0123456789abcdef',
        ),
        // Too short
        _validManifestMap(sha256: '0123456789abcdef'),
        // Non-hex
        _validManifestMap(sha256: 'g' * 64),
        // Size 0
        _validManifestMap(size: 0),
        // Size > 300 MiB
        _validManifestMap(size: kUpdateMaxInstallerBytes + 1),
        // Notes > 4000 chars
        _validManifestMap(notes: 'x' * (kUpdateMaxNotesLength + 1)),
      ];

      for (final badMap in badCases) {
        final (raw, sig) = await signMap(badMap);
        final result = await verifier.verifyAndParse(
          manifestBytes: raw,
          signatureBase64: sig,
          config: config,
        );
        expect(result, isA<VerifiedManifestFailed>());
        expect(
          (result as VerifiedManifestFailed).kind,
          UpdateVerificationFailureKind.invalidManifest,
        );
      }
    });

    test('version <= current is not offered (anti-rollback)', () async {
      final (raw, sig) = await signMap(
        _validManifestMap(version: '0.9.1', build: 2),
      );
      final ok = await verifier.verifyAndParse(
        manifestBytes: raw,
        signatureBase64: sig,
        config: config,
      ) as VerifiedManifestOk;

      expect(ok.manifest.isNewerThan(AppVersion.parse('0.9.0+9')), isTrue);
      expect(ok.manifest.isNewerThan(AppVersion.parse('0.9.1+1')), isTrue);
      expect(ok.manifest.isNewerThan(AppVersion.parse('0.9.1+2')), isFalse);
      expect(ok.manifest.isNewerThan(AppVersion.parse('0.9.1+3')), isFalse);
      expect(ok.manifest.isNewerThan(AppVersion.parse('0.9.2+0')), isFalse);
    });

    test('schema 2 returns unsupported schema (treated as no update)', () async {
      final (raw, sig) = await signMap(_validManifestMap(schema: 2));
      final result = await verifier.verifyAndParse(
        manifestBytes: raw,
        signatureBase64: sig,
        config: config,
      );

      expect(result, isA<VerifiedManifestUnsupportedSchema>());
      expect((result as VerifiedManifestUnsupportedSchema).schema, 2);
    });
  });
}
