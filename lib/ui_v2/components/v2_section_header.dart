import 'package:flutter/material.dart';

import '../../ui/common/bidi_text.dart';
import '../../ui/l10n/number_format.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Visual hierarchy style for [V2SectionHeader].
enum V2SectionHeaderStyle {
  /// Group heading (`20/26/800`, e.g. year group or artist section title)
  /// with optional count beside it (`AlbumsWide.dc.html`, `stage6-03`).
  title,

  /// Uppercase overline heading (`11/700`, tracking `.12em`, `text.tertiary`)
  /// with optional trailing action or hairline rule (`Components.dc.html`,
  /// `PlaylistsWide.dc.html`).
  overline,
}

/// Presentational section header with title, optional count, optional trailing
/// action, and optional inline hairline divider.
class V2SectionHeader extends StatelessWidget {
  /// Caller-supplied localized section title.
  final String title;

  /// Optional pre-formatted count string (e.g. `"3 albums"` or `"112 tracks"`).
  /// Takes precedence over [count] when both are provided.
  final String? countText;

  /// Optional numeric count formatted via [LocalizedNumberContext].
  final int? count;

  /// Optional trailing action widget (e.g. "See all" or "New" [V2Button]).
  final Widget? trailing;

  /// Typography variant (`title` or `overline`).
  final V2SectionHeaderStyle style;

  /// Whether to draw an expanding 1 px hairline divider after the title
  /// (used in `Components.dc.html` overline headers).
  final bool showDivider;

  /// Optional outer padding.
  final EdgeInsetsGeometry? padding;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2SectionHeader].
  const V2SectionHeader({
    super.key,
    required this.title,
    this.countText,
    this.count,
    this.trailing,
    this.style = V2SectionHeaderStyle.title,
    this.showDivider = false,
    this.padding,
    this.semanticLabel,
  });

  static const double _titleFontSize = 20.0;
  static const double _titleLineHeight = 26.0;
  static const double _titleCountGap = V2Space.s3;
  static const double _overlineDividerGap = V2Space.s4;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final resolvedCount = countText ??
        (count != null ? context.formatCountLocalized(count!) : null);

    final isOverline = style == V2SectionHeaderStyle.overline;
    final displayTitle = (isOverline && tokens.typography.uppercaseOverline)
        ? title.toUpperCase()
        : title;

    final TextStyle titleStyle = isOverline
        ? tokens.typography.overline.copyWith(color: tokens.textTertiary)
        : tokens.typography.headline.copyWith(
            fontSize: _titleFontSize,
            height: _titleLineHeight / _titleFontSize,
            fontWeight: FontWeight.w800,
            color: tokens.textPrimary,
          );

    final TextStyle countStyle = tokens.typography.body.copyWith(
      color: tokens.textSecondary,
    );

    final Widget titleWidget = Flexible(
      child: BidiText(
        displayTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: titleStyle,
      ),
    );

    Widget row;
    if (showDivider) {
      row = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          titleWidget,
          if (resolvedCount != null && resolvedCount.isNotEmpty) ...[
            const SizedBox(width: V2Space.s2),
            Text(
              resolvedCount,
              maxLines: 1,
              softWrap: false,
              style: countStyle,
            ),
          ],
          const SizedBox(width: _overlineDividerGap),
          const Expanded(child: V2Divider()),
          if (trailing != null) ...[
            const SizedBox(width: V2Space.s3),
            trailing!,
          ],
        ],
      );
    } else {
      row = Row(
        crossAxisAlignment: isOverline
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: isOverline
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                titleWidget,
                if (resolvedCount != null && resolvedCount.isNotEmpty) ...[
                  const SizedBox(width: _titleCountGap),
                  Text(
                    resolvedCount,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: countStyle,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: V2Space.s3),
            trailing!,
          ],
        ],
      );
    }

    if (padding != null) {
      row = Padding(padding: padding!, child: row);
    }

    return Semantics(
      header: true,
      label: semanticLabel,
      child: row,
    );
  }
}

/// 1 px hairline divider using `border.subtle` (or `border.default` when
/// [strong] is true) supporting horizontal and vertical orientation.
class V2Divider extends StatelessWidget {
  /// Axis of the hairline.
  final Axis axis;

  /// Hairline thickness in logical pixels (defaults to `1.0`).
  final double thickness;

  /// Optional total extent perpendicular to [axis] (height for horizontal,
  /// width for vertical).
  final double? extent;

  /// Optional start inset (respects RTL).
  final double indent;

  /// Optional end inset (respects RTL).
  final double endIndent;

  /// Uses `border.default` instead of `border.subtle` when true.
  final bool strong;

  /// Creates a [V2Divider].
  const V2Divider({
    super.key,
    this.axis = Axis.horizontal,
    this.thickness = 1.0,
    this.extent,
    this.indent = 0.0,
    this.endIndent = 0.0,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final color = strong ? tokens.borderDefault : tokens.borderSubtle;

    if (axis == Axis.vertical) {
      return SizedBox(
        width: extent ?? thickness,
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: indent, bottom: endIndent),
            child: SizedBox(
              width: thickness,
              height: double.infinity,
              child: ColoredBox(color: color),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: extent ?? thickness,
      child: Center(
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
          child: SizedBox(
            height: thickness,
            width: double.infinity,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }
}
