import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/platform/windows/windows_startup_service.dart';

void main() {
  group('WindowsStartupService', () {
    test('builds exact reg.exe commands for query, add, and delete', () async {
      final recorded = <({String exe, List<String> args})>[];
      var nextExitCode = 1;

      final service = WindowsStartupService(
        isWindowsOverride: true,
        isDebugMode: false,
        executablePathProvider: () => r'C:\Program Files\Aestheticy\aestheticy.exe',
        processRunner: (exe, args) async {
          recorded.add((exe: exe, args: args));
          return ProcessResult(1, nextExitCode, '', '');
        },
      );

      expect(service.isSupported, isTrue);
      expect(service.isBlockedInDebugMode, isFalse);

      // Query when absent -> false
      expect(await service.isEnabled(), isFalse);
      expect(recorded.last.exe, equals('reg.exe'));
      expect(
        recorded.last.args,
        equals(const [
          'query',
          r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
          '/v',
          'Aestheticy',
        ]),
      );

      // Enable
      nextExitCode = 0;
      expect(await service.setEnabled(true), isTrue);
      expect(
        recorded.last.args,
        equals(const [
          'add',
          r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
          '/v',
          'Aestheticy',
          '/t',
          'REG_SZ',
          '/d',
          r'"C:\Program Files\Aestheticy\aestheticy.exe" --minimized',
          '/f',
        ]),
      );

      // Query when present -> true
      expect(await service.isEnabled(), isTrue);

      // Disable
      expect(await service.setEnabled(false), isTrue);
      expect(
        recorded.last.args,
        equals(const [
          'delete',
          r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run',
          '/v',
          'Aestheticy',
          '/f',
        ]),
      );
    });

    test('blocks registry writes in debug mode without calling ProcessRunner', () async {
      var runnerCalls = 0;

      final service = WindowsStartupService(
        isWindowsOverride: true,
        isDebugMode: true,
        executablePathProvider: () => r'C:\debug\aestheticy.exe',
        processRunner: (_, _) async {
          runnerCalls++;
          return ProcessResult(1, 0, '', '');
        },
      );

      expect(service.isSupported, isFalse);
      expect(service.isBlockedInDebugMode, isTrue);
      expect(await service.setEnabled(true), isFalse);
      expect(await service.setEnabled(false), isFalse);
      expect(runnerCalls, equals(0));
    });
  });
}
