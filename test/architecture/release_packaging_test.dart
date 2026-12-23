import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'installer/aestheticy.iss pins AppId, PrivilegesRequired=lowest, and never deletes app data',
    () {
      final issFile = File('installer/aestheticy.iss');
      expect(issFile.existsSync(), isTrue);

      final content = issFile.readAsStringSync();
      final lines = content.split(RegExp(r'\r?\n'));
      final nonCommentLines = lines
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty && !line.startsWith(';'))
          .toList();
      final activeContent = nonCommentLines.join('\n');

      // Fixed AppId GUID (escaped with double '{{' for Inno Setup).
      expect(
        activeContent,
        contains('AppId={{93B57A42-31F4-4869-8223-6B14D2241710}'),
      );
      expect(activeContent, contains('PrivilegesRequired=lowest'));
      expect(activeContent, contains('DisableProgramGroupPage=yes'));
      expect(activeContent, contains('UsePreviousTasks=yes'));
      expect(activeContent, contains('CloseApplications=yes'));
      expect(activeContent, contains('RestartApplications=no'));
      expect(
        activeContent,
        contains(r'DefaultDirName={localappdata}\Programs\Aestheticy'),
      );

      // Silent update relaunch must preserve interactive postinstall entry and
      // relaunch only when both silent AND /RELAUNCH=1 is passed.
      expect(
        activeContent,
        contains('Flags: nowait postinstall skipifsilent'),
      );
      expect(
        activeContent,
        contains(
          'Flags: nowait runasoriginaluser skipifnotsilent; Check: ShouldRelaunch',
        ),
      );
      expect(activeContent, contains('[Code]'));
      expect(activeContent, contains('function ShouldRelaunch(): Boolean;'));
      expect(
        activeContent,
        contains("Result := ExpandConstant('{param:RELAUNCH|0}') = '1';"),
      );

      // Must never contain delete sections or code directives targeting app-data/user folders.
      expect(
        RegExp(r'^\[(?:UninstallDelete|InstallDelete)\]', multiLine: true)
            .hasMatch(activeContent),
        isFalse,
        reason:
            'Installer must only remove {app} via standard uninstall tracking and never define [UninstallDelete] or [InstallDelete].',
      );
      expect(
        RegExp(
          r'\b(?:DelTree|DeleteFile)\b[^\n]*(?:userappdata|localappdata|appdata|userdata|library|backups|music)',
          caseSensitive: false,
        ).hasMatch(activeContent),
        isFalse,
        reason:
            'Installer must never run delete helpers targeting app-data or music directories.',
      );
      expect(
        RegExp(
          r'\{userappdata\}',
          caseSensitive: false,
        ).hasMatch(activeContent),
        isFalse,
        reason:
            'Installer must not reference {userappdata} (Aestheticy data lives in %APPDATA%).',
      );

      // Optional Open With registration must target Applications\aestheticy.exe only,
      // never default extension handlers under Software\Classes\.ext.
      expect(
        activeContent,
        contains(r'Software\Classes\Applications\{#MyAppExeName}\shell\open\command'),
      );
      for (final ext in const [
        '.mp3',
        '.flac',
        '.m4a',
        '.wav',
        '.ogg',
        '.opus',
        '.aac',
        '.wma',
        '.ape',
        '.wv',
        '.aiff',
        '.dsf',
        '.dff',
      ]) {
        expect(
          activeContent,
          contains('ValueName: "$ext"'),
          reason: 'Missing Open With SupportedTypes entry for $ext',
        );
      }
      expect(
        RegExp(
          r'Subkey:\s*"Software\\Classes\\\.',
          caseSensitive: false,
        ).hasMatch(activeContent),
        isFalse,
        reason: 'Installer must not register Aestheticy as default file handler.',
      );
    },
  );

  test(
    'GitHub workflow files never echo secrets and release workflow stays properly guarded',
    () {
      final workflowsDir = Directory('.github/workflows');
      expect(workflowsDir.existsSync(), isTrue);

      final workflowFiles = workflowsDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yml') || f.path.endsWith('.yaml'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

      expect(workflowFiles, isNotEmpty);

      final forbiddenEchoPattern = RegExp(
        r'(?:echo|Write-Host|Write-Output)\s+[^\n]*\$\{\{\s*secrets\.',
        caseSensitive: false,
      );

      for (final file in workflowFiles) {
        final content = file.readAsStringSync();
        expect(
          content.contains(r'echo ${{ secrets.'),
          isFalse,
          reason: '${file.path} must never contain "echo \${{ secrets."',
        );
        expect(
          forbiddenEchoPattern.hasMatch(content),
          isFalse,
          reason: '${file.path} must never print GitHub secrets.',
        );

        final lines = content.split(RegExp(r'\r?\n'));
        var inSteps = false;
        var stepsIndent = 0;
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          final trimmed = line.trim();
          if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

          final indent = line.length - line.trimLeft().length;
          if (RegExp(r'^steps:\s*(?:#.*)?$').hasMatch(trimmed)) {
            inSteps = true;
            stepsIndent = indent;
            continue;
          }
          if (inSteps && indent <= stepsIndent && !trimmed.startsWith('-')) {
            inSteps = false;
          }

          if (inSteps && RegExp(r'^(?:-\s+)?if\s*:').hasMatch(trimmed)) {
            expect(
              RegExp(r'\bsecrets\.').hasMatch(trimmed),
              isFalse,
              reason:
                  '${file.path}:${i + 1}: step-level if: must not reference secrets context directly',
            );
          }
        }
      }

      final releaseWorkflow = File('.github/workflows/release-windows.yml');
      expect(releaseWorkflow.existsSync(), isTrue);
      final releaseContent = releaseWorkflow.readAsStringSync();

      for (final path in const [
        '.github/workflows/build-windows.yml',
        '.github/workflows/release-windows.yml',
      ]) {
        final workflow = File(path);
        expect(workflow.existsSync(), isTrue);
        final content = workflow.readAsStringSync();
        final unzipIndex = content.indexOf('- name: Install unzip');
        final flutterActionIndex = content.indexOf('uses: subosito/flutter-action');
        expect(
          unzipIndex,
          greaterThan(-1),
          reason: '$path must define an "Install unzip" step',
        );
        expect(
          flutterActionIndex,
          greaterThan(-1),
          reason: '$path must use subosito/flutter-action',
        );
        expect(
          unzipIndex,
          lessThan(flutterActionIndex),
          reason:
              '$path must run "Install unzip" BEFORE the subosito/flutter-action step',
        );
        expect(content, contains('choco install unzip -y --no-progress'));
        expect(content, contains("flutter-version: '3.47.9'"));
        expect(content, contains('cache: true'));
      }

      expect(releaseContent, contains('contents: write'));
      expect(releaseContent, contains("flutter-version: '3.47.9'"));
      expect(releaseContent, contains('HAS_SIGNING:'));
      expect(releaseContent, contains("if: env.HAS_SIGNING == 'true'"));
      expect(releaseContent, contains('HAS_RELEASES_PUBLISH:'));
      expect(
        releaseContent,
        contains(
          r"secrets.RELEASES_REPO_TOKEN != '' && secrets.UPDATE_SIGNING_KEY != ''",
        ),
      );
      expect(
        releaseContent,
        contains("if: env.HAS_RELEASES_PUBLISH == 'true'"),
      );
      expect(
        releaseContent,
        contains("if: env.HAS_RELEASES_PUBLISH != 'true'"),
      );
      expect(
        releaseContent,
        contains('github.repository_owner'),
      );
      expect(releaseContent, contains('aestheticy-releases'));
      expect(releaseContent, contains('build/release-assets/latest.json'));
      expect(releaseContent, contains('build/release-assets/latest.json.sig'));
      expect(
        releaseContent,
        contains('dart run tool/sign_update_manifest.dart build/release-assets/latest.json'),
      );
      expect(
        releaseContent,
        contains('dart run tool/verify_update_manifest.dart build/release-assets/latest.json build/release-assets/latest.json.sig'),
      );
      expect(releaseContent, contains('kUpdateReleasesOwner'));
      expect(releaseContent, contains('kUpdatePublicKeyBase64'));
      expect(releaseContent, contains('::notice::'));
      expect(
        releaseContent,
        contains(
          "if: github.event_name == 'push' && startsWith(github.ref, 'refs/tags/v') && env.HAS_RELEASES_PUBLISH == 'true'",
        ),
      );
      expect(releaseContent, contains("'--repo', \$publicRepo"));
      expect(releaseContent, contains("'--prerelease'"));
      expect(releaseContent, contains('GITHUB_STEP_SUMMARY'));
      expect(releaseContent, contains('gh release create'));
      expect(releaseContent, contains('--draft'));
      expect(releaseContent, contains('vcruntime140.dll'));
      expect(releaseContent, contains('vcruntime140_1.dll'));
      expect(releaseContent, contains('msvcp140.dll'));
      expect(releaseContent, contains('SHA256SUMS.txt'));

      // Ensure signing and verification run BEFORE upload & publish, and
      // manifest generation runs after SHA256SUMS.txt.
      final sumsIdx = releaseContent.indexOf('- name: Write SHA256SUMS.txt');
      final manifestIdx =
          releaseContent.indexOf('- name: Generate update manifest (latest.json)');
      final signIdx =
          releaseContent.indexOf('- name: Sign update manifest (latest.json.sig)');
      final verifyIdx =
          releaseContent.indexOf('- name: Verify update manifest signature');
      final validateIdx = releaseContent
          .indexOf('- name: Validate update config and embedded public key');
      final uploadIdx =
          releaseContent.indexOf('- name: Upload release artifacts');
      final publicPublishIdx = releaseContent
          .indexOf('- name: Create draft release in public releases repo');
      expect(sumsIdx, greaterThan(-1));
      expect(manifestIdx, greaterThan(sumsIdx));
      expect(signIdx, greaterThan(manifestIdx));
      expect(verifyIdx, greaterThan(signIdx));
      expect(validateIdx, greaterThan(verifyIdx));
      expect(uploadIdx, greaterThan(validateIdx));
      expect(publicPublishIdx, greaterThan(uploadIdx));

      // Secrets must be supplied only via env vars, never on CLI arguments.
      expect(
        RegExp(r'sign_update_manifest\.dart[^\n]*secrets\.').hasMatch(releaseContent),
        isFalse,
      );
      expect(
        RegExp(r'gh\s+release\s+create[^\n]*secrets\.').hasMatch(releaseContent),
        isFalse,
      );
    },
  );
}
