import 'package:flutter/widgets.dart';

/// Style overrides for TypeSet formatting.
@immutable
final class TypeSetStyle {
  /// Creates a style config.
  const TypeSetStyle({
    this.boldStyle,
    this.italicStyle,
    this.underlineStyle,
    this.strikethroughStyle,
    this.linkStyle,
    this.monospaceStyle,
    this.markerColor,
  });

  /// Creates link, code and marker styles from plain colors, such as the ones
  /// in your app's theme. A color you leave out keeps the default.
  factory TypeSetStyle.fromColors({
    Color? link,
    Color? code,
    Color? codeBackground,
    Color? marker,
  }) {
    return TypeSetStyle(
      linkStyle: link == null
          ? null
          : TextStyle(
              color: link,
              decoration: TextDecoration.underline,
              decorationColor: link,
            ),
      monospaceStyle: code == null && codeBackground == null
          ? null
          : TextStyle(
              fontFamily: 'Courier',
              color: code,
              backgroundColor: codeBackground,
            ),
      markerColor: marker,
    );
  }

  /// Style applied to `*bold*` text.
  final TextStyle? boldStyle;

  /// Style applied to `_italic_` text.
  final TextStyle? italicStyle;

  /// Style applied to `__underline__` text.
  ///
  /// Flutter draws all of a text run's decorations with one
  /// `decorationThickness`, `decorationColor` and `decorationStyle`. Where
  /// underline, strikethrough and links nest (`__~text~__`), those values
  /// apply to every line on that text, so a thick underline also makes the
  /// strikethrough thick.
  final TextStyle? underlineStyle;

  /// Style applied to `~strikethrough~` text.
  ///
  /// See [underlineStyle] for how decoration settings combine when nested.
  final TextStyle? strikethroughStyle;

  /// Style applied to AutoLinked URLs.
  final TextStyle? linkStyle;

  /// Style applied to `` `code` `` text.
  final TextStyle? monospaceStyle;

  /// Color for formatting markers (editing mode only).
  final Color? markerColor;

  /// Returns a copy with the given fields replaced.
  TypeSetStyle copyWith({
    TextStyle? boldStyle,
    TextStyle? italicStyle,
    TextStyle? underlineStyle,
    TextStyle? strikethroughStyle,
    TextStyle? linkStyle,
    TextStyle? monospaceStyle,
    Color? markerColor,
  }) {
    return TypeSetStyle(
      boldStyle: boldStyle ?? this.boldStyle,
      italicStyle: italicStyle ?? this.italicStyle,
      underlineStyle: underlineStyle ?? this.underlineStyle,
      strikethroughStyle: strikethroughStyle ?? this.strikethroughStyle,
      linkStyle: linkStyle ?? this.linkStyle,
      monospaceStyle: monospaceStyle ?? this.monospaceStyle,
      markerColor: markerColor ?? this.markerColor,
    );
  }

  /// Merges [override] on top of this style.
  TypeSetStyle merge(TypeSetStyle? override) {
    if (override == null) return this;

    return TypeSetStyle(
      boldStyle: override.boldStyle ?? boldStyle,
      italicStyle: override.italicStyle ?? italicStyle,
      underlineStyle: override.underlineStyle ?? underlineStyle,
      strikethroughStyle: override.strikethroughStyle ?? strikethroughStyle,
      linkStyle: override.linkStyle ?? linkStyle,
      monospaceStyle: override.monospaceStyle ?? monospaceStyle,
      markerColor: override.markerColor ?? markerColor,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TypeSetStyle &&
          runtimeType == other.runtimeType &&
          boldStyle == other.boldStyle &&
          italicStyle == other.italicStyle &&
          underlineStyle == other.underlineStyle &&
          strikethroughStyle == other.strikethroughStyle &&
          linkStyle == other.linkStyle &&
          monospaceStyle == other.monospaceStyle &&
          markerColor == other.markerColor;

  @override
  int get hashCode => Object.hash(
        boldStyle,
        italicStyle,
        underlineStyle,
        strikethroughStyle,
        linkStyle,
        monospaceStyle,
        markerColor,
      );
}
