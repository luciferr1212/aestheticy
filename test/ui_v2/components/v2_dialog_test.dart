import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_button.dart';
import 'package:aestheticy/ui_v2/components/v2_dialog.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

Widget _wrapApp(
  Widget home, {
  TextDirection textDirection = TextDirection.ltr,
  String language = 'en',
}) {
  return MaterialApp(
    theme: buildV2Theme(themeId: V2ThemeId.defaultTheme, language: language),
    home: Directionality(
      textDirection: textDirection,
      child: GlassScope(
        controller: GlassController(quality: GlassQuality.full),
        child: Scaffold(body: home),
      ),
    ),
  );
}

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  testWidgets('danger confirm defaults focus to Cancel and Esc closes',
      (tester) async {
    final cancelFocus = FocusNode();
    addTearDown(cancelFocus.dispose);
    var cancelled = 0;
    var confirmed = 0;

    await tester.pumpWidget(
      _wrapApp(
        Center(
          child: V2ConfirmDialog(
            variant: V2ConfirmVariant.danger,
            title: 'Delete playlist?',
            body: 'The tracks stay in your library.',
            confirmLabel: 'Delete playlist',
            cancelFocusNode: cancelFocus,
            onCancel: () => cancelled++,
            onConfirm: () => confirmed++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(cancelFocus.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(cancelled, equals(1));
    expect(confirmed, equals(0));
  });

  testWidgets('Enter activates focused confirm button on normal dialog',
      (tester) async {
    final confirmFocus = FocusNode();
    addTearDown(confirmFocus.dispose);
    var confirmed = 0;

    await tester.pumpWidget(
      _wrapApp(
        Center(
          child: V2ConfirmDialog(
            variant: V2ConfirmVariant.normal,
            title: 'Remove folder?',
            body: 'Your files are not deleted.',
            confirmLabel: 'Remove',
            confirmFocusNode: confirmFocus,
            onConfirm: () => confirmed++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    confirmFocus.requestFocus();
    await tester.pump();
    expect(confirmFocus.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(confirmed, equals(1));
  });

  testWidgets('withField validates on submit and re-validates while editing',
      (tester) async {
    String? saved;

    await tester.pumpWidget(
      _wrapApp(
        Center(
          child: V2ConfirmDialog(
            variant: V2ConfirmVariant.withField,
            title: 'Save queue as playlist',
            body: 'The 23 tracks in your queue become a new playlist.',
            confirmLabel: 'Save',
            fieldHintText: 'Playlist name',
            maxLength: 60,
            validator: (value) =>
                value.trim().isEmpty ? 'Give the playlist a name.' : null,
            onConfirmWithValue: (value) => saved = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Empty untouched field shows no error yet.
    expect(find.text('Give the playlist a name.'), findsNothing);

    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Give the playlist a name.'), findsOneWidget);
    expect(saved, isNull);

    await tester.enterText(find.byType(TextField), 'Late night');
    await tester.pump();
    expect(find.text('Give the playlist a name.'), findsNothing);
    expect(find.text('10 / 60'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(saved, equals('Late night'));
  });

  testWidgets('RTL flips action buttons order and renders dialog width 420',
      (tester) async {
    await tester.pumpWidget(
      _wrapApp(
        const Center(
          child: V2ConfirmDialog(
            variant: V2ConfirmVariant.normal,
            title: 'إزالة المجلد؟',
            body: 'لن يتم حذف ملفاتك.',
            confirmLabel: 'إزالة',
            cancelLabel: 'إلغاء',
          ),
        ),
        textDirection: TextDirection.rtl,
        language: 'ar',
      ),
    );
    await tester.pumpAndSettle();

    final dialogSize = tester.getSize(find.byType(V2ConfirmDialog));
    expect(dialogSize.width, closeTo(V2SystemUi.dialogWidth, 0.5));

    final cancelRect = tester.getRect(find.text('إلغاء'));
    final confirmRect = tester.getRect(find.text('إزالة'));
    // In RTL, start (Cancel) is to the right of end (Confirm).
    expect(cancelRect.left, greaterThan(confirmRect.right));
  });

  testWidgets('V2ModalSheetChrome renders header, close button, and body',
      (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      _wrapApp(
        Center(
          child: V2ModalSheetChrome(
            title: 'Artist rules',
            subtitle: 'Merged and never-split rules.',
            onClose: () => closed++,
            child: const Text('Rule row'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Artist rules'), findsOneWidget);
    expect(find.text('Merged and never-split rules.'), findsOneWidget);
    expect(find.text('Rule row'), findsOneWidget);
    expect(
      tester.getSize(find.byType(V2ModalSheetChrome)).width,
      closeTo(V2SystemUi.modalSheetWidth, 0.5),
    );

    await tester.tap(find.byType(V2Button));
    await tester.pump();
    expect(closed, equals(1));
  });
}
