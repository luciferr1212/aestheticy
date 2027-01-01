import 'package:flutter/material.dart';

import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Visual variant for [V2Badge].
enum V2BadgeVariant {
  /// Neutral badge for quality (`FLAC`, `24-bit / 96 kHz`), lyrics timing,
  /// and `MERGED` artist labels.
  neutral,

  /// Stop-after-current armed badge: sand text on sand 14% fill with sand 30% ring.
  stopAfter,
}

/// Compact metadata / status badge (`height 20`, `radius 5`, `padding 0 8`).
///
/// The caller supplies already-localized [label] text from `AppStrings` or
/// technical metadata; [V2Badge] never embeds hardcoded strings.
class V2Badge extends StatelessWidget {
  /// Already-localized badge text provided by the caller.
  final String label;

  /// Visual variant (`neutral` or `stopAfter`).
  final V2BadgeVariant variant;

  /// Visual height (defaults to `20.0` from `Components.dc.html`,
  /// `ArtistMerge.dc.html`, and `RatingStopAfter.dc.html`).
  final double height;

  /// Forces left-to-right rendering for technical labels (e.g. `FLAC`, `24-bit / 96 kHz`)
  /// inside RTL Arabic layouts (`RTL.dc.html`).
  final bool forceLtr;

  /// Optional accessibility label (defaults to [label]).
  final String? semanticLabel;

  /// Creates a [V2Badge].
  const V2Badge({
    super.key,
    required this.label,
    this.variant = V2BadgeVariant.neutral,
    this.height = V2ComponentTokens.badgeNeutralHeight,
    this.forceLtr = false,
    this.semanticLabel,
  });

  /// Creates a neutral badge (quality, timing, `MERGED`).
  const V2Badge.neutral({
    super.key,
    required this.label,
    this.height = V2ComponentTokens.badgeNeutralHeight,
    this.forceLtr = false,
    this.semanticLabel,
  }) : variant = V2BadgeVariant.neutral;

  /// Creates a stop-after-current badge (sand text on sand 14% fill + 30% ring).
  const V2Badge.stopAfter({
    super.key,
    required this.label,
    this.height = V2ComponentTokens.badgeNeutralHeight,
    this.forceLtr = false,
    this.semanticLabel,
  }) : variant = V2BadgeVariant.stopAfter;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final Color fill;
    final Color border;
    final Color textColor;

    switch (variant) {
      case V2BadgeVariant.neutral:
        fill = tokens.badgeNeutralFill;
        border = tokens.badgeNeutralRing;
        textColor = tokens.badgeNeutralText;
      case V2BadgeVariant.stopAfter:
        fill = tokens.tintStopAfterFill;
        border = tokens.tintStopAfterRing;
        textColor = tokens.accentText;
    }

    final baseStyle = tokens.typography.overline;
    final fontSize =
        baseStyle.fontSize ?? V2ComponentTokens.badgeNeutralFontSize;
    final textStyle = baseStyle.copyWith(
      fontWeight: V2ComponentTokens.badgeNeutralWeight,
      letterSpacing: tokens.typography.uppercaseOverline
          ? fontSize * V2ComponentTokens.badgeNeutralTrackingEm
          : 0.0,
      color: textColor,
    );

    Widget text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: textStyle,
    );

    if (forceLtr) {
      text = Directionality(
        textDirection: TextDirection.ltr,
        child: text,
      );
    }

    return Semantics(
      label: semanticLabel ?? label,
      excludeSemantics: semanticLabel != null,
      child: Container(
        height: height,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: V2ComponentTokens.badgeNeutralPaddingX,
        ),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(
            V2ComponentTokens.badgeNeutralRadius,
          ),
          border: Border.all(color: border, width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [text],
        ),
      ),
    );
  }
}
