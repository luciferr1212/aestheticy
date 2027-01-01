import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_button.dart';
import 'v2_inputs.dart';
import 'v2_surface.dart';

/// Variant for [V2ConfirmDialog] (`PatternConfirm.dc.html`).
enum V2ConfirmVariant {
  /// Standard confirmation: ghost Cancel + primary confirm button.
  normal,

  /// Destructive confirmation: ghost Cancel (default focus) + danger button.
  danger,

  /// Prompt dialog with a single inline-validated [V2TextField].
  withField,
}

/// Callback validating text in [V2ConfirmVariant.withField].
///
/// Return a localized error message string if invalid, or `null` if valid.
typedef V2DialogFieldValidator = String? Function(String value);

/// Glass confirmation / single-field prompt dialog (`PatternConfirm.dc.html`).
///
/// * Width `420` (`V2SystemUi.dialogWidth`), padding `24`, radius `22`.
/// * Default focus on Cancel for `normal` and `danger` (safe action first),
///   and on the text field for `withField`.
/// * `Esc` closes/cancels without invoking confirm.
/// * `Enter` activates the focused button, or submits when inside the field.
class V2ConfirmDialog extends StatefulWidget {
  /// Visual and behavioural variant.
  final V2ConfirmVariant variant;

  /// Already localized title text (`17/800`).
  final String title;

  /// Already localized explanatory body (`13/20`).
  final String body;

  /// Already localized confirm action label (never generic "OK"/"Yes").
  final String confirmLabel;

  /// Optional already localized cancel label (defaults to `common.cancel`).
  final String? cancelLabel;

  /// Invoked when cancelled via Cancel button or `Esc`.
  final VoidCallback? onCancel;

  /// Invoked when confirmed for `normal` and `danger` variants.
  final VoidCallback? onConfirm;

  /// Invoked with the trimmed field value when `withField` validates cleanly.
  final ValueChanged<String>? onConfirmWithValue;

  /// Optional initial text for `withField`.
  final String initialValue;

  /// Optional placeholder text for `withField`.
  final String? fieldHintText;

  /// Optional helper message below the field before an error is shown.
  final String? fieldHelperText;

  /// Optional maximum input length (also renders `len / max` counter if [showCounter]).
  final int? maxLength;

  /// Whether to render the trailing `len / max` counter when [maxLength] is set.
  final bool showCounter;

  /// Optional inline validator for `withField`.
  final V2DialogFieldValidator? validator;

  /// Optional external [FocusNode] for the Cancel button (useful in tests).
  final FocusNode? cancelFocusNode;

  /// Optional external [FocusNode] for the Confirm button (useful in tests).
  final FocusNode? confirmFocusNode;

  /// Optional external [FocusNode] for the text field (useful in tests).
  final FocusNode? fieldFocusNode;

  /// Creates a [V2ConfirmDialog].
  const V2ConfirmDialog({
    super.key,
    required this.variant,
    required this.title,
    required this.body,
    required this.confirmLabel,
    this.cancelLabel,
    this.onCancel,
    this.onConfirm,
    this.onConfirmWithValue,
    this.initialValue = '',
    this.fieldHintText,
    this.fieldHelperText,
    this.maxLength,
    this.showCounter = true,
    this.validator,
    this.cancelFocusNode,
    this.confirmFocusNode,
    this.fieldFocusNode,
  });

  @override
  State<V2ConfirmDialog> createState() => _V2ConfirmDialogState();
}

class _V2ConfirmDialogState extends State<V2ConfirmDialog> {
  TextEditingController? _textController;
  String? _errorText;
  bool _hasValidated = false;

  @override
  void initState() {
    super.initState();
    if (widget.variant == V2ConfirmVariant.withField) {
      _textController = TextEditingController(text: widget.initialValue);
    }
  }

  @override
  void dispose() {
    _textController?.dispose();
    super.dispose();
  }

  void _handleCancel() {
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      Navigator.of(context).maybePop(false);
    }
  }

  void _handleConfirm() {
    if (widget.variant == V2ConfirmVariant.withField) {
      final raw = _textController?.text ?? '';
      final error = widget.validator?.call(raw);
      if (error != null) {
        setState(() {
          _hasValidated = true;
          _errorText = error;
        });
        return;
      }
      final trimmed = raw.trim();
      if (widget.onConfirmWithValue != null) {
        widget.onConfirmWithValue!(trimmed);
      } else {
        Navigator.of(context).maybePop(trimmed);
      }
      return;
    }

    if (widget.onConfirm != null) {
      widget.onConfirm!();
    } else {
      Navigator.of(context).maybePop(true);
    }
  }

  void _handleFieldChanged(String value) {
    setState(() {
      if (_hasValidated) {
        _errorText = widget.validator?.call(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final cancelText = widget.cancelLabel ?? context.t('common.cancel');
    final isFieldVariant = widget.variant == V2ConfirmVariant.withField;
    final confirmVariant = widget.variant == V2ConfirmVariant.danger
        ? V2ButtonVariant.danger
        : V2ButtonVariant.primary;

    final String? counterText = (isFieldVariant &&
            widget.showCounter &&
            widget.maxLength != null &&
            _textController != null)
        ? '${_textController!.text.length} / ${widget.maxLength}'
        : null;

    return Actions(
      actions: <Type, Action<Intent>>{
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) {
            _handleCancel();
            return null;
          },
        ),
      },
      child: Focus(
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              matchesShortcut(event, AppShortcutId.back)) {
            _handleCancel();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: FocusScope(
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: widget.title,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: V2SystemUi.dialogWidth,
              ),
              child: SizedBox(
                width: V2SystemUi.dialogWidth,
                child: V2Surface(
                  kind: V2SurfaceKind.glass,
                  elevation: V2SurfaceElevation.e4,
                  borderRadius: V2SystemUi.dialogRadius,
                  glassTier: V2GlassTier.floating,
                  padding: const EdgeInsets.all(V2Space.s6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.title,
                        textAlign: TextAlign.start,
                        style: tokens.typography.title.copyWith(
                          fontSize: 17.0,
                          fontWeight: FontWeight.w800,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: V2Space.s2),
                      Text(
                        widget.body,
                        textAlign: TextAlign.start,
                        style: tokens.typography.body.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                      if (isFieldVariant) ...[
                        const SizedBox(height: V2Space.s4),
                        Focus(
                          skipTraversal: true,
                          autofocus: true,
                          child: V2TextField(
                            controller: _textController,
                            focusNode: widget.fieldFocusNode,
                            hintText: widget.fieldHintText,
                            helperText: widget.fieldHelperText,
                            errorText: _errorText,
                            maxLength: widget.maxLength,
                            counterText: counterText,
                            onChanged: _handleFieldChanged,
                            onSubmitted: (_) => _handleConfirm(),
                          ),
                        ),
                      ],
                      const SizedBox(height: V2Space.s5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          V2Button(
                            label: cancelText,
                            variant: V2ButtonVariant.ghost,
                            size: V2ButtonSize.md,
                            focusNode: widget.cancelFocusNode,
                            autofocus: !isFieldVariant,
                            onPressed: _handleCancel,
                          ),
                          const SizedBox(width: V2Space.s2),
                          V2Button(
                            label: widget.confirmLabel,
                            variant: confirmVariant,
                            size: V2ButtonSize.md,
                            focusNode: widget.confirmFocusNode,
                            onPressed: _handleConfirm,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a [V2ConfirmDialog] (`normal` or `danger`) over the token scrim and
/// returns `true` when confirmed, `false` when cancelled, or `null` when
/// dismissed via barrier.
Future<bool?> showV2ConfirmDialog(
  BuildContext context, {
  required V2ConfirmVariant variant,
  required String title,
  required String body,
  required String confirmLabel,
  String? cancelLabel,
}) {
  assert(variant != V2ConfirmVariant.withField);
  final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
  final textDirection = Directionality.of(context);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel ?? context.t('common.cancel'),
    barrierColor: V2SystemUi.dialogScrim,
    transitionDuration:
        reduceMotion ? V2Motion.reduced : V2Motion.micro,
    pageBuilder: (dialogContext, _, _) {
      return Directionality(
        textDirection: textDirection,
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: V2ConfirmDialog(
              variant: variant,
              title: title,
              body: body,
              confirmLabel: confirmLabel,
              cancelLabel: cancelLabel,
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: reduceMotion ? Curves.linear : V2Motion.decelerate,
      );
      if (reduceMotion) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Shows a [V2ConfirmDialog] (`withField`) over the token scrim and returns
/// the validated trimmed text when saved, or `null` when cancelled/dismissed.
Future<String?> showV2PromptDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  String? cancelLabel,
  String initialValue = '',
  String? fieldHintText,
  String? fieldHelperText,
  int? maxLength,
  bool showCounter = true,
  V2DialogFieldValidator? validator,
}) {
  final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
  final textDirection = Directionality.of(context);
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel ?? context.t('common.cancel'),
    barrierColor: V2SystemUi.dialogScrim,
    transitionDuration:
        reduceMotion ? V2Motion.reduced : V2Motion.micro,
    pageBuilder: (dialogContext, _, _) {
      return Directionality(
        textDirection: textDirection,
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: V2ConfirmDialog(
              variant: V2ConfirmVariant.withField,
              title: title,
              body: body,
              confirmLabel: confirmLabel,
              cancelLabel: cancelLabel,
              initialValue: initialValue,
              fieldHintText: fieldHintText,
              fieldHelperText: fieldHelperText,
              maxLength: maxLength,
              showCounter: showCounter,
              validator: validator,
              onCancel: () => Navigator.of(dialogContext).pop(null),
              onConfirmWithValue: (value) =>
                  Navigator.of(dialogContext).pop(value),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: reduceMotion ? Curves.linear : V2Motion.decelerate,
      );
      return FadeTransition(opacity: curved, child: child);
    },
  );
}

/// Reusable floating glass modal sheet chrome for Smart playlist editor,
/// Library folders, and Artist rules (`stage6-14` §2 Rules sheet).
///
/// Defaults to width `680` (`V2SystemUi.searchWidth`), padding `24`, radius
/// `22` (`V2SystemUi.dialogRadius`), and glass fill alpha `0.82`.
class V2ModalSheetChrome extends StatelessWidget {
  /// Already localized sheet title (`20/800`).
  final String title;

  /// Optional already localized subtitle (`13/20` secondary).
  final String? subtitle;

  /// Main sheet content (placed inside a flexible scrollable area when tall).
  final Widget child;

  /// Optional footer row (e.g. Cancel + Save buttons).
  final Widget? footer;

  /// Optional close callback (defaults to `Navigator.maybePop`).
  final VoidCallback? onClose;

  /// Maximum width of the modal sheet (defaults to `V2SystemUi.modalSheetWidth`).
  final double maxWidth;

  /// Maximum height constraint for the modal sheet.
  final double? maxHeight;

  /// Whether to wrap [child] in a [SingleChildScrollView].
  final bool scrollable;

  /// Creates a [V2ModalSheetChrome].
  const V2ModalSheetChrome({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.footer,
    this.onClose,
    this.maxWidth = V2SystemUi.modalSheetWidth,
    this.maxHeight,
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final closeLabel = context.t('common.close');

    void close() {
      if (onClose != null) {
        onClose!();
      } else {
        Navigator.of(context).maybePop();
      }
    }

    final Widget bodyContent = scrollable
        ? Flexible(
            child: SingleChildScrollView(
              child: child,
            ),
          )
        : Flexible(child: child);

    return Actions(
      actions: <Type, Action<Intent>>{
        DismissIntent: CallbackAction<DismissIntent>(
          onInvoke: (_) {
            close();
            return null;
          },
        ),
      },
      child: Focus(
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              matchesShortcut(event, AppShortcutId.back)) {
            close();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: FocusScope(
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: title,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxWidth,
                maxHeight: maxHeight ?? double.infinity,
              ),
              child: SizedBox(
                width: maxWidth,
                child: V2Surface(
                  kind: V2SurfaceKind.glass,
                  elevation: V2SurfaceElevation.e4,
                  borderRadius: V2SystemUi.modalSheetRadius,
                  glassTier: V2GlassTier.sheet,
                  padding: const EdgeInsets.all(V2SystemUi.modalSheetPadding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  textAlign: TextAlign.start,
                                  style: tokens.typography.headline.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: tokens.textPrimary,
                                  ),
                                ),
                                if (subtitle != null &&
                                    subtitle!.isNotEmpty) ...[
                                  const SizedBox(height: V2Space.s1),
                                  Text(
                                    subtitle!,
                                    textAlign: TextAlign.start,
                                    style: tokens.typography.body.copyWith(
                                      color: tokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: V2Space.s3),
                          V2Button.icon(
                            icon: Icons.close_rounded,
                            semanticLabel: closeLabel,
                            variant: V2ButtonVariant.ghost,
                            size: V2ButtonSize.md,
                            onPressed: close,
                          ),
                        ],
                      ),
                      const SizedBox(height: V2Space.s4),
                      bodyContent,
                      if (footer != null) ...[
                        const SizedBox(height: V2Space.s5),
                        footer!,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Presents a [V2ModalSheetChrome] centered over the token scrim.
Future<T?> showV2ModalSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
  final textDirection = Directionality.of(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.t('common.close'),
    barrierColor: V2SystemUi.dialogScrim,
    transitionDuration:
        reduceMotion ? V2Motion.reduced : V2Motion.micro,
    pageBuilder: (sheetContext, _, _) {
      final maxH = MediaQuery.sizeOf(sheetContext).height *
          V2SystemUi.modalSheetMaxHeightFraction;
      return Directionality(
        textDirection: textDirection,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(V2Space.s6),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: Material(
                type: MaterialType.transparency,
                child: builder(sheetContext),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: reduceMotion ? Curves.linear : V2Motion.decelerate,
      );
      return FadeTransition(opacity: curved, child: child);
    },
  );
}
