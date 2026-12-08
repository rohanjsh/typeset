/// Word-boundary rules for the `*`, `_`, `__` and `~` markers.
///
/// A marker inside a word (`snake_case_name`, `2*3*4`) is literal text.
/// Scripts that are written without spaces between words, or that attach
/// particles to them (Chinese, Japanese, Korean, Thai, ...), don't count, so
/// markers still work in the middle of such text.
library;

/// Whether the character just before [index] is part of a word.
bool typesetWordBefore(String text, int index) {
  if (index <= 0) return false;
  var start = index - 1;
  if (start > 0 && _isLowSurrogate(text.codeUnitAt(start))) start--;
  return _isWord(text.substring(start, index));
}

/// Whether the character at [index] is part of a word.
bool typesetWordAfter(String text, int index) {
  if (index >= text.length) return false;
  var end = index + 1;
  if (end < text.length && _isLowSurrogate(text.codeUnitAt(end))) end++;
  return _isWord(text.substring(index, end));
}

bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

final RegExp _letterMarkOrNumber = RegExp(r'[\p{L}\p{M}\p{N}]', unicode: true);

final RegExp _unspacedScript = RegExp(
  r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}'
  r'\p{Script=Hangul}\p{Script=Thai}\p{Script=Lao}\p{Script=Khmer}'
  // The Japanese long-vowel marks belong to no single script.
  r'\p{Script=Myanmar}ーｰ]',
  unicode: true,
);

bool _isWord(String character) {
  final unit = character.codeUnitAt(0);
  if (unit < 0x80) {
    final lower = unit | 0x20;
    return (unit >= 0x30 && unit <= 0x39) || (lower >= 0x61 && lower <= 0x7A);
  }
  // Emoji variation selectors are marks, but an emoji is not a word.
  if (unit >= 0xFE00 && unit <= 0xFE0F) return false;
  return _letterMarkOrNumber.hasMatch(character) &&
      !_unspacedScript.hasMatch(character);
}
