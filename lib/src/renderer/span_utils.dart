import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// A rendered text leaf with fully inherited styling and recognizers.
final class TypesetRenderedLeaf {
  /// Creates a rendered leaf.
  const TypesetRenderedLeaf({
    required this.text,
    required this.style,
    required this.recognizer,
  });

  /// The leaf text content.
  final String text;

  /// The fully resolved style at this leaf.
  final TextStyle style;

  /// Gesture recognizer (e.g. link tap), if any.
  final GestureRecognizer? recognizer;
}

/// Flattens an InlineSpan tree into leaves with inherited styles.
List<TypesetRenderedLeaf> collectRenderedTextLeaves(
  Iterable<InlineSpan> spans,
) {
  final out = <TypesetRenderedLeaf>[];

  void visit(
    InlineSpan current,
    TextStyle inheritedStyle,
    GestureRecognizer? inheritedRecognizer,
  ) {
    if (current is! TextSpan) return;

    final effectiveStyle = inheritedStyle.merge(current.style);
    final effectiveRecognizer = current.recognizer ?? inheritedRecognizer;
    final text = current.text;
    if (text != null && text.isNotEmpty) {
      out.add(
        TypesetRenderedLeaf(
          text: text,
          style: effectiveStyle,
          recognizer: effectiveRecognizer,
        ),
      );
    }

    for (final child in current.children ?? const <InlineSpan>[]) {
      visit(child, effectiveStyle, effectiveRecognizer);
    }
  }

  for (final span in spans) {
    visit(span, const TextStyle(), null);
  }

  return out;
}

/// Re-inserts escape backslashes into rendered [spans].
///
/// [escapeOffsets] are source offsets (ascending) of backslashes that were
/// consumed by the parser, so the rendered text is one character shorter per
/// escape. Each backslash is inserted before the character it escaped, in
/// that character's style with [markerColor] applied, so the painted text
/// matches the source text character for character.
List<InlineSpan> restoreEscapeSpans(
  List<InlineSpan> spans,
  List<int> escapeOffsets, {
  Color? markerColor,
}) {
  if (escapeOffsets.isEmpty) return spans;

  final out = <InlineSpan>[];
  var escapeIndex = 0;
  var offset = 0;

  // The k-th consumed backslash sits before rendered offset (source - k).
  int nextInsertAt() => escapeIndex < escapeOffsets.length
      ? escapeOffsets[escapeIndex] - escapeIndex
      : -1;

  for (final leaf in collectRenderedTextLeaves(spans)) {
    final leafEnd = offset + leaf.text.length;
    var cursor = 0;

    // Backslashes in the leaf's own style: rebuild the leaf's text once.
    // (Appending piece by piece would re-copy the merged text per escape.)
    if (markerColor == null) {
      final buffer = StringBuffer();
      for (var at = nextInsertAt();
          at >= offset && at < leafEnd;
          at = nextInsertAt()) {
        buffer
          ..write(leaf.text.substring(cursor, at - offset))
          ..write(r'\');
        cursor = at - offset;
        escapeIndex += 1;
      }
      buffer.write(leaf.text.substring(cursor));
      appendTextSpanLeaf(
        out,
        text: buffer.toString(),
        style: leaf.style,
        recognizer: leaf.recognizer,
      );
      offset = leafEnd;
      continue;
    }

    for (var at = nextInsertAt();
        at >= offset && at < leafEnd;
        at = nextInsertAt()) {
      final split = at - offset;
      appendTextSpanLeaf(
        out,
        text: leaf.text.substring(cursor, split),
        style: leaf.style,
        recognizer: leaf.recognizer,
      );
      appendTextSpanLeaf(
        out,
        text: r'\',
        style: leaf.style.merge(TextStyle(color: markerColor)),
        recognizer: leaf.recognizer,
      );
      cursor = split;
      escapeIndex += 1;
    }

    appendTextSpanLeaf(
      out,
      text: leaf.text.substring(cursor),
      style: leaf.style,
      recognizer: leaf.recognizer,
    );
    offset = leafEnd;
  }

  return out;
}

/// Merges [decoration] into the existing decoration on [style].
TextStyle addTextDecoration(TextStyle style, TextDecoration decoration) {
  final existing = style.decoration;
  final combined = existing == null
      ? decoration
      : TextDecoration.combine([existing, decoration]);
  return style.copyWith(decoration: combined);
}

/// Appends a text leaf, coalescing with the previous span if compatible.
void appendTextSpanLeaf(
  List<InlineSpan> out, {
  required String text,
  required TextStyle style,
  GestureRecognizer? recognizer,
}) {
  if (text.isEmpty) return;

  final last = out.isEmpty ? null : out.last;
  if (last is TextSpan &&
      last.children == null &&
      last.style == style &&
      identical(last.recognizer, recognizer)) {
    out[out.length - 1] = TextSpan(
      text: '${last.text ?? ''}$text',
      style: style,
      recognizer: recognizer,
    );
    return;
  }

  out.add(TextSpan(text: text, style: style, recognizer: recognizer));
}
