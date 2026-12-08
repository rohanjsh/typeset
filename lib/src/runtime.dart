import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:typeset/src/config/autolink_config.dart';
import 'package:typeset/src/config/config.dart';
import 'package:typeset/src/config/config_provider.dart';
import 'package:typeset/src/config/global_config.dart';
import 'package:typeset/src/config/style.dart';
import 'package:typeset/src/document.dart';

/// Resolves config through local, scoped, global, and default layers.
///
/// [textColor] is the color of the surrounding text. The default link, code
/// and marker colors are chosen from it, so they follow light and dark themes
/// without depending on a design library.
TypeSetConfig resolveTypeSetConfig(
  BuildContext context, {
  TypeSetConfig? local,
  Color? textColor,
}) {
  return TypeSetConfig.resolve(
    local: local,
    scoped: TypeSetConfigProvider.maybeOf(context),
    global: TypeSetGlobalConfig.current,
    defaults: TypeSetConfig.defaults().merge(
      TypeSetConfig(style: _defaultStyle(textColor)),
    ),
  );
}

TypeSetStyle _defaultStyle(Color? textColor) {
  // Light text means a dark background.
  final onDark = textColor != null && textColor.computeLuminance() > 0.4;
  final base = textColor ?? const Color(0xFF808080);
  return TypeSetStyle.fromColors(
    link: onDark ? const Color(0xFF8AB4F8) : const Color(0xFF0B57D0),
    codeBackground: base.withAlpha(0x14),
    marker: base.withAlpha(0x80),
  );
}

/// Manages document caching and gesture recognizer lifecycle.
final class TypeSetRuntimeSession {
  /// Creates a session.
  ///
  /// With [useSharedCache] false the session keeps only its own last
  /// document and never reads or writes the shared document cache.
  /// A text field uses that: every keystroke is a new text that nothing else
  /// will show again, and storing them would push chat messages out of the
  /// shared cache.
  TypeSetRuntimeSession({this.useSharedCache = true});

  /// Whether documents are looked up in, and added to, the shared cache.
  final bool useSharedCache;

  List<GestureRecognizer> _recognizers = <GestureRecognizer>[];
  TypeSetDocument? _cachedDocument;
  String? _cachedInputText;
  TypeSetAutoLinkConfig? _cachedCompileAutoLinkConfig;

  /// Renders content with caching and recognizer management.
  List<InlineSpan> render({
    required String inputText,
    required TypeSetConfig config,
    bool showDelimiters = false,
  }) {
    final nextRecognizers = <GestureRecognizer>[];
    final document = _resolveDocument(
      inputText: inputText,
      autoLinkConfig: config.autoLinkConfig,
    );

    final spans = document.render(
      style: config.style,
      showDelimiters: showDelimiters,
      linkRecognizerBuilder: config.autoLinkConfig?.linkRecognizerBuilder,
      onLinkRecognizerCreated: nextRecognizers.add,
    );

    _replaceRecognizers(nextRecognizers);
    return spans;
  }

  /// Clears cache and disposes all recognizers.
  void clear() {
    _cachedDocument = null;
    _cachedInputText = null;
    _cachedCompileAutoLinkConfig = null;
    _replaceRecognizers(const <GestureRecognizer>[]);
  }

  /// Releases all session resources.
  void dispose() {
    clear();
  }

  TypeSetDocument _resolveDocument({
    required String inputText,
    required TypeSetAutoLinkConfig? autoLinkConfig,
  }) {
    final compileConfig = _compileAutoLinkConfig(autoLinkConfig);

    if (_cachedDocument != null &&
        _cachedInputText == inputText &&
        _cachedCompileAutoLinkConfig == compileConfig) {
      return _cachedDocument!;
    }

    final globalCache =
        useSharedCache ? TypeSetGlobalConfig.documentCache : null;
    final nextDocument = globalCache != null
        ? globalCache.getOrCompile(inputText, autoLinkConfig: compileConfig)
        : TypeSetDocument.compile(inputText, autoLinkConfig: compileConfig);

    _cachedDocument = nextDocument;
    _cachedInputText = inputText;
    _cachedCompileAutoLinkConfig = compileConfig;
    return nextDocument;
  }

  static TypeSetAutoLinkConfig? _compileAutoLinkConfig(
    TypeSetAutoLinkConfig? autoLinkConfig,
  ) {
    return autoLinkConfig?.copyWith(linkRecognizerBuilder: null);
  }

  void _replaceRecognizers(List<GestureRecognizer> nextRecognizers) {
    final previousRecognizers = _recognizers;
    _recognizers = nextRecognizers;
    for (final recognizer in previousRecognizers) {
      recognizer.dispose();
    }
  }
}
