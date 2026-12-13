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
      expect(activeContent, contains('CloseApplications=yes'));
      expect(
        activeContent,
        contains(r'DefaultDirName={localappdata}\Programs\Aestheticy'),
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
      expect(releaseContent, contains('gh release create'));
      expect(releaseContent, contains('--draft'));
      expect(releaseContent, contains('vcruntime140.dll'));
      expect(releaseContent, contains('vcruntime140_1.dll'));
      expect(releaseContent, contains('msvcp140.dll'));
      expect(releaseContent, contains('SHA256SUMS.txt'));
    },
  );
}
