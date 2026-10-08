import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typeset/src/document.dart';
import 'package:typeset/src/parser/parser.dart';
import 'package:typeset/typeset.dart';

String parse(String s, [TypeSetAutoLinkConfig? c]) =>
    const TypesetParser().parse(s, autoLinkConfig: c).toString();

/// Median time of [run] over a few repetitions, in microseconds.
double timeUs(void Function() run) {
  final samples = <int>[];
  for (var k = 0; k < 5; k++) {
    final sw = Stopwatch()..start();
    run();
    samples.add(sw.elapsedMicroseconds);
  }
  samples.sort();
  return samples[2].toDouble();
}

/// Time grows about ×10 when the input grows ×10 (quadratic would be ×100).
void expectLinear(String Function(int n) build, {bool editor = false}) {
  void run(String s) {
    final doc = TypeSetDocument.compile(s);
    if (editor) doc.render(showDelimiters: true);
  }

  final small = build(20000);
  final large = build(200000);
  run(small);
  run(large); // warm up
  final ratio = timeUs(() => run(large)) / timeUs(() => run(small));
  expect(
    ratio,
    lessThan(25),
    reason: 'grew ×${ratio.toStringAsFixed(0)} for ×10 input',
  );
}

void main() {
  group('one pass: links are read with formatting', () {
    test('formatting characters inside a URL stay part of it', () {
      expect(
        parse('https://x.com/a_b_c'),
        '[Link(url: https://x.com/a_b_c, label: [Text("https://x.com/a_b_c")])]',
      );
      expect(
        parse('https://x.dev/?q=a*b*c'),
        '[Link(url: https://x.dev/?q=a*b*c, label: [Text("https://x.dev/?q=a*b*c")])]',
      );
    });

    test('a Wikipedia-style link with _( ) is kept whole', () {
      expect(
          parse('(https://en.wikipedia.org/wiki/Foo_(bar))'),
          '[Text("("), Link(url: https://en.wikipedia.org/wiki/Foo_(bar), '
          'label: [Text("https://en.wikipedia.org/wiki/Foo_(bar)")]), Text(")")]');
    });

    test('a trailing delimiter still closes the style around the URL', () {
      expect(
          parse('*see www.flutter.dev*.'),
          '[Style(TypesetStyle.bold, [Text("see "), Link(url: https://www.flutter.dev, '
          'label: [Text("www.flutter.dev")])]), Text(".")]');
      expect(
          parse('_see https://x.com/a_b_'),
          '[Style(TypesetStyle.italic, [Text("see "), Link(url: https://x.com/a_b, '
          'label: [Text("https://x.com/a_b")])])]');
    });

    test('code spans and escapes end a URL', () {
      expect(
        parse('www.a.dev`x`'),
        '[Link(url: https://www.a.dev, label: [Text("www.a.dev")]), Code("x")]',
      );
      expect(
        parse(r'www.a.dev\*'),
        '[Link(url: https://www.a.dev, label: [Text("www.a.dev")]), Text("*")]',
      );
    });

    test('a rejected URL is formatted like any other text', () {
      expect(
        parse('old http://a.dev/*x* link', TypeSetAutoLinkConfig.httpsOnly),
        '[Text("old http://a.dev/"), Style(TypesetStyle.bold, [Text("x")]), Text(" link")]',
      );
    });
  });

  group('AutoLink edges (talk/KNOWN_ISSUES.md #48, #49)', () {
    test('#48 schemes are case-insensitive (keyboards capitalise)', () {
      expect(
        parse('Https://example.com'),
        '[Link(url: https://example.com, label: [Text("Https://example.com")])]',
      );
      expect(
        parse('HTTP://EXAMPLE.COM'),
        '[Link(url: http://EXAMPLE.COM, label: [Text("HTTP://EXAMPLE.COM")])]',
      );
      expect(
        parse('WWW.example.com'),
        '[Link(url: https://WWW.example.com, label: [Text("WWW.example.com")])]',
      );
    });

    test("#49 a trailing ' or … is not part of the URL", () {
      expect(
        parse("'https://x.dev'"),
        '[Text("\'"), Link(url: https://x.dev, label: [Text("https://x.dev")]), Text("\'")]',
      );
      expect(
        parse('http://x.dev…'),
        '[Link(url: http://x.dev, label: [Text("http://x.dev")]), Text("…")]',
      );
    });

    test('#49 full-width / CJK punctuation ends a URL', () {
      expect(
        parse('https://x.dev，然后'),
        '[Link(url: https://x.dev, label: [Text("https://x.dev")]), Text("，然后")]',
      );
      expect(
        parse('见https://x.dev。'),
        '[Text("见"), Link(url: https://x.dev, label: [Text("https://x.dev")]), Text("。")]',
      );
    });

    test('IDN hosts still link', () {
      expect(
        parse('https://例子.测试/x'),
        '[Link(url: https://例子.测试/x, label: [Text("https://例子.测试/x")])]',
      );
    });
  });

  group('linear time (talk/KNOWN_ISSUES.md #45, #46, #47)', () {
    test(
      '#45 a URL followed by many )',
      () => expectLinear((n) => 'www.a.dev/x${')' * n}'),
    );
    test('#46 runs of markers', () {
      expectLinear((n) => '*' * n);
      expectLinear((n) => '_' * n);
      expectLinear((n) => '__' * (n ~/ 2));
    });
    test(
      '#47 editor rendering with many escapes',
      () => expectLinear((n) => r'\*' * (n ~/ 2), editor: true),
    );
    test('plain chat and links stay linear', () {
      expectLinear(
        (n) => ('Deploy is *done*, see https://a.dev/x_y ' * (n ~/ 40 + 1))
            .substring(0, n),
      );
    });
  });

  testWidgets(
      '#50 an inline customValidator is a new closure each build '
      '(re-parses)', (tester) async {
    // Documented, not fixable: functions compare by identity. Hoist the
    // config (or the validator) out of build() to keep the cache effective.
    final cache = TypeSetDocumentCache();
    final previous = TypeSetGlobalConfig.documentCache;
    TypeSetGlobalConfig.documentCache = cache;
    addTearDown(() => TypeSetGlobalConfig.documentCache = previous);
    final hoisted = TypeSetConfig(
      autoLinkConfig: TypeSetAutoLinkConfig(customValidator: (u) => true),
    );
    Widget app(int tick, {required bool inline}) => Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              Text('$tick'),
              TypeSet(
                'see https://x.dev',
                config: inline
                    ? TypeSetConfig(
                        autoLinkConfig:
                            TypeSetAutoLinkConfig(customValidator: (u) => true),
                      )
                    : hoisted,
              ),
            ],
          ),
        );
    for (var t = 0; t < 5; t++) {
      await tester.pumpWidget(app(t, inline: false));
    }
    expect(cache.misses, 1);
    for (var t = 0; t < 5; t++) {
      await tester.pumpWidget(app(t, inline: true));
    }
    expect(cache.misses, 6);
  });
}
