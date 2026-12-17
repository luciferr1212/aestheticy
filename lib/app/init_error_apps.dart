import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:aestheticy/ui/l10n/app_strings.dart';

/// Fallback screen shown when the audio engine fails to initialize.
class AudioInitErrorApp extends StatelessWidget {
  /// The error description.
  final String error;

  /// The stack trace, if available.
  final String stackTrace;

  /// Creates an [AudioInitErrorApp].
  const AudioInitErrorApp({
    super.key,
    required this.error,
    this.stackTrace = '',
  });

  @override
  Widget build(BuildContext context) {
    final fullError = stackTrace.isNotEmpty ? '$error\n\n$stackTrace' : error;

    return MaterialApp(
      title: 'Aestheticy — Audio Error',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Aestheticy / by mido'),
          backgroundColor: const Color(0xFF1E1E1E),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.redAccent, size: 36),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Audio Engine Initialization Failed',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'The audio engine (libmpv) could not be loaded or initialized on this device. '
                    'Please copy the error log below and report it:',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 200,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        fullError,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: Colors.amberAccent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Builder(
                    builder: (ctx) => ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: fullError));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Error copied to clipboard!')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy Error Log'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fallback screen shown when the library database fails to open.
class LibraryInitErrorApp extends StatelessWidget {
  /// The error description.
  final String error;

  /// The stack trace, if available.
  final String stackTrace;

  /// Creates a [LibraryInitErrorApp].
  const LibraryInitErrorApp({
    super.key,
    required this.error,
    this.stackTrace = '',
  });

  @override
  Widget build(BuildContext context) {
    final fullError = stackTrace.isNotEmpty ? '$error\n\n$stackTrace' : error;

    return MaterialApp(
      title: 'Aestheticy — Database Error',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Aestheticy / by mido'),
          backgroundColor: const Color(0xFF1E1E1E),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.folder_off, color: Colors.redAccent, size: 36),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Library database failed to open',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'The local library database could not be opened or migrated on this device. '
                    'Please copy the error log below and report it:',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    height: 200,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        fullError,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: Colors.amberAccent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Builder(
                    builder: (ctx) => ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: fullError));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Error copied to clipboard!')),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy Error Log'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fallback screen shown when an unexpected fatal exception occurs during
/// bootstrap (outside audio or library DB initialization).
///
/// Uses [AppStrings] when `en`/`ar` locale is available, or bilingual EN/AR
/// text otherwise, and ensures the process exits when closed.
class StartupFatalErrorApp extends StatefulWidget {
  /// The error description.
  final String error;

  /// The stack trace, if available.
  final String stackTrace;

  /// Optional explicit language code (`'en'` or `'ar'`). When omitted, falls
  /// back to the platform dispatcher locale, or bilingual EN/AR if unavailable.
  final String? languageCode;

  /// Callback invoked when the user clicks Close or closes the window.
  /// Defaults to `exit(1)`.
  final VoidCallback? onClose;

  /// Creates a [StartupFatalErrorApp].
  const StartupFatalErrorApp({
    super.key,
    required this.error,
    this.stackTrace = '',
    this.languageCode,
    this.onClose,
  });

  @override
  State<StartupFatalErrorApp> createState() => _StartupFatalErrorAppState();
}

class _StartupFatalErrorAppState extends State<StartupFatalErrorApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: () async {
        _triggerClose();
        return AppExitResponse.exit;
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    _lifecycleListener = null;
    super.dispose();
  }

  void _triggerClose() {
    final handler = widget.onClose;
    if (handler != null) {
      handler();
    } else {
      exit(1);
    }
  }

  String? _resolveKnownLanguage() {
    final raw = (widget.languageCode ??
            WidgetsBinding.instance.platformDispatcher.locale.languageCode)
        .toLowerCase();
    if (raw == 'en' || raw == 'ar') return raw;
    return null;
  }

  String _localized(String key, String? lang) {
    if (lang != null) {
      return AppStrings.t(key, language: lang);
    }
    return '${AppStrings.t(key, language: 'en')} — ${AppStrings.t(key, language: 'ar')}';
  }

  @override
  Widget build(BuildContext context) {
    final fullError = widget.stackTrace.isNotEmpty
        ? '${widget.error}\n\n${widget.stackTrace}'
        : widget.error;
    final lang = _resolveKnownLanguage();
    final isRtl = lang == 'ar';
    final title = _localized('startup.fatalTitle', lang);
    final body = _localized('startup.fatalBody', lang);
    final copyLabel = _localized('startup.copyDetails', lang);
    final copiedMsg = _localized('startup.detailsCopied', lang);
    final closeLabel = _localized('startup.closeApp', lang);

    return MaterialApp(
      title: 'Aestheticy — $title',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF121212),
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Aestheticy / by mido'),
            backgroundColor: const Color(0xFF1E1E1E),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.redAccent,
                          size: 36,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      body,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 200,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          fullError,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: Colors.amberAccent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Builder(
                      builder: (ctx) => Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              key: const Key('startup_fatal_copy_button'),
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: fullError),
                                );
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(copiedMsg)),
                                );
                              },
                              icon: const Icon(Icons.copy, size: 18),
                              label: Text(copyLabel),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton.icon(
                            key: const Key('startup_fatal_close_button'),
                            onPressed: _triggerClose,
                            icon: const Icon(Icons.close, size: 18),
                            label: Text(closeLabel),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
