import 'package:typeset/src/ast/nodes.dart';
import 'package:typeset/src/config/autolink_config.dart';
import 'package:typeset/src/reserved.dart';
import 'package:typeset/src/word_boundary.dart';

/// Parses markup text into an AST in a single left-to-right pass.
/// Supports: `*bold*`, `_italic_`, `__underline__`, `~strikethrough~`,
/// `` `code` ``, `\escape`, and AutoLink URLs (`http://`, `https://`,
/// `www.`), which are recognised in the same pass.
///
/// The `*`, `_`, `__` and `~` markers don't format inside a word.
final class TypesetParser {
  /// Creates a parser.
  const TypesetParser();

  /// Parses [input] into an AST. AutoLink detection follows
  /// [autoLinkConfig] (defaults: `http` and `https`); a config with no
  /// allowed schemes disables it.
  List<TypesetNode> parse(
    String input, {
    TypeSetAutoLinkConfig? autoLinkConfig,
  }) {
    if (input.isEmpty) return const <TypesetNode>[];
    final config = autoLinkConfig ?? _defaultAutoLinkConfig;
    return _Scanner(
      input,
      config.allowedSchemes.isEmpty ? null : config,
    ).run();
  }
}

final TypeSetAutoLinkConfig _defaultAutoLinkConfig = TypeSetAutoLinkConfig();

/// An open style (or the root). Text after its last child node is kept in
/// [_pending] and becomes a node only when a non-text node follows or the
/// frame ends, so every character is copied a constant number of times.
final class _Frame {
  _Frame({required this.delimiter, required this.style});

  final String? delimiter;
  final TypesetStyle? style;
  final List<TypesetNode> children = <TypesetNode>[];
  StringBuffer? _pending;

  bool get hasPendingText => _pending != null && _pending!.isNotEmpty;

  bool get isEmpty => children.isEmpty && !hasPendingText;

  void write(String text) => (_pending ??= StringBuffer()).write(text);

  /// Turns pending text into a text node before a non-text node is added.
  void materialize() {
    if (!hasPendingText) return;
    children.add(TypesetTextNode(_pending.toString()));
    _pending!.clear();
  }

  void add(TypesetNode node) {
    materialize();
    children.add(node);
  }
}

final class _Scanner {
  _Scanner(this.input, this.linkConfig)
      : lastBacktick = input.lastIndexOf(TypesetReserved.monospaceChar);

  final String input;

  /// Null when AutoLink is disabled.
  final TypeSetAutoLinkConfig? linkConfig;

  /// A backtick before this index has a closing partner later on.
  final int lastBacktick;

  final List<_Frame> frames = <_Frame>[_Frame(delimiter: null, style: null)];
  int i = 0;

  /// Start of the current run of literal characters, or -1.
  int textRunStart = -1;

  /// A rejected URL candidate is skipped as a whole (as a regex match
  /// would be), so link detection never rescans the same characters.
  int noLinkBefore = 0;

  _Frame get top => frames.last;

  /// Moves the current literal run into the top frame's pending text.
  void endTextRun() {
    if (textRunStart >= 0) {
      top.write(input.substring(textRunStart, i));
      textRunStart = -1;
    }
  }

  List<TypesetNode> run() {
    while (i < input.length) {
      final c = input.codeUnitAt(i);
      var literalLength = 1;

      if (c == _backslash) {
        // Only consume a backslash before a reserved character; any other
        // backslash (file paths) stays literal.
        if (i + 1 < input.length && _isEscapable(input.codeUnitAt(i + 1))) {
          endTextRun();
          top.write(input[i + 1]);
          i += 2;
          continue;
        }
      } else if (c == _backtick) {
        final end = input.indexOf(TypesetReserved.monospaceChar, i + 1);
        if (end != -1) {
          endTextRun();
          top.add(TypesetCodeNode(input.substring(i + 1, end)));
          i = end + 1;
          continue;
        }
      } else if (c == _star || c == _underscore || c == _tilde) {
        final delimiter = _readDelimiter(c);
        final canClose = _canClose(delimiter.length);
        final canOpen = _canOpen(delimiter.length);

        if (frames.length > 1 && top.delimiter == delimiter && canClose) {
          endTextRun();
          final closing = frames.removeLast();
          if (closing.isEmpty) {
            top.write('$delimiter$delimiter');
          } else {
            closing.materialize();
            top.add(
              TypesetStyleNode(
                style: closing.style!,
                children: closing.children,
              ),
            );
          }
          i += delimiter.length;
          continue;
        }

        final crosses =
            frames.take(frames.length - 1).any((f) => f.delimiter == delimiter);
        if (crosses || !canOpen) {
          literalLength = delimiter.length;
        } else {
          endTextRun();
          frames.add(
            _Frame(delimiter: delimiter, style: _styleFor(delimiter)),
          );
          i += delimiter.length;
          continue;
        }
      } else if (((c | 0x20) == _h || (c | 0x20) == _w) &&
          linkConfig != null &&
          i >= noLinkBefore) {
        if (_tryLink()) continue;
      }

      // Literal text — start or continue a run.
      if (textRunStart < 0) textRunStart = i;
      i += literalLength;
    }

    endTextRun();

    // Unclosed styles: their delimiter and content become literal content of
    // the parent.
    while (frames.length > 1) {
      final unclosed = frames.removeLast()..materialize();
      top.write(unclosed.delimiter!);
      for (final child in unclosed.children) {
        if (child is TypesetTextNode) {
          top.write(child.text);
        } else {
          top.add(child);
        }
      }
    }

    top.materialize();
    return top.children;
  }

  /// Reads a URL starting at [i]. Adds a link node and advances past it if
  /// the URL is valid under [linkConfig]; returns false otherwise.
  bool _tryLink() {
    final prefix = _urlPrefixLength(input, i);
    if (prefix == 0) return false;

    // The URL runs to whitespace, full-width/CJK punctuation, a backtick that
    // opens a code span, or an escape.
    var end = i;
    while (end < input.length) {
      final u = input.codeUnitAt(end);
      if (_isRegexSpace(u) || _isCjkPunctuation(u)) break;
      if (u == _backtick && end < lastBacktick) break;
      if (u == _backslash &&
          end + 1 < input.length &&
          _isEscapable(input.codeUnitAt(end + 1))) {
        break;
      }
      end++;
    }
    if (end <= i + prefix) return false;
    noLinkBefore = end;

    // Boundary: the URL starts a text segment, or follows a character that
    // can't continue a word or address.
    final atTextStart = textRunStart < 0 && !top.hasPendingText;
    if (!atTextStart && _isAutoLinkContinuation(input.codeUnitAt(i - 1))) {
      return false;
    }

    final urlEnd = _trimUrlEnd(i, end);
    if (urlEnd <= i + prefix) return false;
    final text = input.substring(i, urlEnd);
    final url = _normalizeUrl(text, prefix);
    if (!_isValidAutoLink(url, linkConfig!)) return false;

    endTextRun();
    top.add(
      TypesetLinkNode(
        url: url,
        label: <TypesetNode>[TypesetTextNode(text)],
      ),
    );
    i = urlEnd;
    return true;
  }

  /// End of the URL in input[start, end): trailing punctuation is trimmed,
  /// a closing bracket only when it has no opening partner inside the URL,
  /// and a trailing delimiter is left to close a style that is open.
  /// Bracket counts are kept incrementally, so this is linear.
  int _trimUrlEnd(int start, int end) {
    // Closes minus opens.
    var parens = 0;
    var brackets = 0;
    var braces = 0;
    for (var k = start; k < end; k++) {
      switch (input.codeUnitAt(k)) {
        case _lparen:
          parens--;
        case _rparen:
          parens++;
        case _lbracket:
          brackets--;
        case _rbracket:
          brackets++;
        case _lbrace:
          braces--;
        case _rbrace:
          braces++;
      }
    }

    bool open(String delimiter) =>
        frames.skip(1).any((f) => f.delimiter == delimiter);

    var e = end;
    while (e > start) {
      final last = input.codeUnitAt(e - 1);
      if (last == _underscore &&
          e - 2 >= start &&
          input.codeUnitAt(e - 2) == _underscore &&
          open(TypesetReserved.underlineChar)) {
        e -= 2;
        continue;
      }
      if ((last == _star || last == _underscore || last == _tilde) &&
          open(String.fromCharCode(last))) {
        e -= 1;
        continue;
      }
      final trim = switch (last) {
        _dot ||
        _comma ||
        _excl ||
        _question ||
        _colon ||
        _quote ||
        _apostrophe ||
        _gt ||
        _semi ||
        _ellipsis =>
          true,
        _rparen => parens > 0,
        _rbracket => brackets > 0,
        _rbrace => braces > 0,
        _ => false,
      };
      if (!trim) break;
      if (last == _rparen) parens--;
      if (last == _rbracket) brackets--;
      if (last == _rbrace) braces--;
      e -= 1;
    }
    return e;
  }

  String _readDelimiter(int c) {
    if (c == _underscore &&
        i + 1 < input.length &&
        input.codeUnitAt(i + 1) == _underscore) {
      return TypesetReserved.underlineChar;
    }
    return String.fromCharCode(c);
  }

  bool _canOpen(int delimiterLength) {
    final next = i + delimiterLength;
    return next < input.length &&
        !_isWhitespace(input.codeUnitAt(next)) &&
        !typesetWordBefore(input, i);
  }

  bool _canClose(int delimiterLength) =>
      i > 0 &&
      !_isWhitespace(input.codeUnitAt(i - 1)) &&
      !typesetWordAfter(input, i + delimiterLength);
}

/// Source offsets of the backslashes that the parser consumes as escapes.
///
/// Mirrors the escape and code-span handling of the scanner: a backslash
/// inside a code span is literal, and an escaped backtick doesn't open one.
/// Editing mode uses this to paint the backslashes the AST doesn't keep.
List<int> typesetEscapeOffsets(String input) {
  final offsets = <int>[];
  var i = 0;

  while (i < input.length) {
    final c = input.codeUnitAt(i);

    if (c == _backslash) {
      if (i + 1 < input.length && _isEscapable(input.codeUnitAt(i + 1))) {
        offsets.add(i);
        i += 2;
      } else {
        i += 1;
      }
      continue;
    }

    if (c == _backtick) {
      final end = input.indexOf(TypesetReserved.monospaceChar, i + 1);
      i = end == -1 ? i + 1 : end + 1;
      continue;
    }

    i += 1;
  }

  return offsets;
}

TypesetStyle _styleFor(String delimiter) {
  return switch (delimiter) {
    TypesetReserved.boldChar => TypesetStyle.bold,
    TypesetReserved.italicChar => TypesetStyle.italic,
    TypesetReserved.underlineChar => TypesetStyle.underline,
    TypesetReserved.strikethroughChar => TypesetStyle.strikethrough,
    _ => throw StateError('Unsupported delimiter: $delimiter'),
  };
}

/// Length of `http://`, `https://` or `www.` at [i] (ASCII case-insensitive:
/// phone keyboards capitalise the first word), else 0.
int _urlPrefixLength(String input, int i) {
  bool at(String lower) {
    if (i + lower.length > input.length) return false;
    for (var k = 0; k < lower.length; k++) {
      final c = input.codeUnitAt(i + k);
      final l = lower.codeUnitAt(k);
      if (c != l && (c | 0x20) != l) return false;
    }
    return true;
  }

  if (at('https://')) return 8;
  if (at('http://')) return 7;
  if (at('www.')) return 4;
  return 0;
}

/// `www.` gets `https://`; an `http(s)://` scheme is lower-cased.
String _normalizeUrl(String text, int prefixLength) {
  if (prefixLength == 4) return 'https://$text';
  final scheme = text.substring(0, prefixLength);
  final lower = scheme.toLowerCase();
  return lower == scheme ? text : '$lower${text.substring(prefixLength)}';
}

bool _isValidAutoLink(String url, TypeSetAutoLinkConfig config) {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  if (!config.allowedSchemes.contains(uri.scheme)) return false;
  if (uri.host.isEmpty) return false;
  if (config.allowedDomains != null &&
      !config.allowedDomains!.hasMatch(uri.host)) {
    return false;
  }
  if (config.customValidator != null && !config.customValidator!(uri)) {
    return false;
  }
  return true;
}

bool _isEscapable(int c) =>
    c == _backslash ||
    c == _star ||
    c == _underscore ||
    c == _tilde ||
    c == _backtick;

bool _isWhitespace(int c) {
  return switch (c) {
    0x09 || 0x0A || 0x0B || 0x0C || 0x0D || 0x20 || 0x85 || 0xA0 => true,
    _ => false,
  };
}

/// ECMAScript `\s`: where a URL ends.
bool _isRegexSpace(int c) =>
    c == 0x20 ||
    (c >= 0x09 && c <= 0x0D) ||
    c == 0xA0 ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200A) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0x3000 ||
    c == 0xFEFF;

/// CJK symbols and punctuation (、。「」…) and full-width forms (，！？：),
/// which end a URL: CJK text often follows a URL without a space.
bool _isCjkPunctuation(int c) =>
    (c >= 0x3000 && c <= 0x303F) || (c >= 0xFF00 && c <= 0xFF65);

bool _isAutoLinkContinuation(int c) {
  final isDigit = c >= 0x30 && c <= 0x39;
  final isUpper = c >= 0x41 && c <= 0x5A;
  final isLower = c >= 0x61 && c <= 0x7A;
  return isDigit ||
      isUpper ||
      isLower ||
      c == 0x40 || // @
      c == _underscore ||
      c == 0x2D || // -
      c == _dot ||
      c == 0x2F; // /
}

const _h = 0x68;
const _w = 0x77;
const _star = 0x2A;
const _underscore = 0x5F;
const _tilde = 0x7E;
const _backtick = 0x60;
const _backslash = 0x5C;
const _dot = 0x2E;
const _comma = 0x2C;
const _excl = 0x21;
const _question = 0x3F;
const _colon = 0x3A;
const _quote = 0x22;
const _apostrophe = 0x27;
const _gt = 0x3E;
const _semi = 0x3B;
const _ellipsis = 0x2026;
const _lparen = 0x28;
const _rparen = 0x29;
const _lbracket = 0x5B;
const _rbracket = 0x5D;
const _lbrace = 0x7B;
const _rbrace = 0x7D;
