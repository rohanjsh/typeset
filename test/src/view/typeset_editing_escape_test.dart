// TypeSet must keep working in apps on the SDK's Material library, which
// Flutter 3.50 deprecates.
// ignore_for_file: deprecated_member_use

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typeset/typeset.dart';

void main() {
  group('TypeSetEditingController escapes', () {
    setUp(TypeSetGlobalConfig.reset);

    Future<TextSpan> pumpSpan(
      WidgetTester tester,
      TypeSetEditingController controller,
    ) async {
      late TextSpan result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (BuildContext context) {
              result = controller.buildTextSpan(
                context: context,
                style: const TextStyle(),
                withComposing: false,
              );
              return Container();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets('paints escape backslashes so text and caret stay in sync',
        (tester) async {
      final controller =
          TypeSetEditingController(text: r'Rename *\*.tmp files* first');
      addTearDown(controller.dispose);

      final span = await pumpSpan(tester, controller);

      expect(span.toPlainText(), controller.text);
    });

    testWidgets('escape backslash uses the marker color', (tester) async {
      final controller = TypeSetEditingController(
        text: r'a\*b',
        config: const TypeSetConfig(
          style: TypeSetStyle(markerColor: Color(0xFF00FF00)),
        ),
      );
      addTearDown(controller.dispose);

      final span = await pumpSpan(tester, controller);
      TextSpan? backslash;
      span.visitChildren((child) {
        if (child is TextSpan && child.text == r'\') backslash = child;
        return true;
      });

      expect(backslash?.style?.color, const Color(0xFF00FF00));
    });

    testWidgets('backslashes inside code and before plain chars are kept',
        (tester) async {
      for (final text in <String>[
        r'`a\*b` \*c\*',
        r'C:\Users\rohan\logs',
        r'\\*bold*',
        r'\`not code` *b\_c*',
        r'www.flutter.dev/\_x \~',
        r'trailing \',
      ]) {
        final controller = TypeSetEditingController(text: text);
        addTearDown(controller.dispose);

        final span = await pumpSpan(tester, controller);

        expect(span.toPlainText(), text, reason: text);
      }
    });

    testWidgets('painted text equals controller text for random input',
        (tester) async {
      const alphabet = <String>[
        'a',
        'b',
        ' ',
        '*',
        '_',
        '__',
        '~',
        '`',
        r'\',
        '.',
        '/',
        ':',
        'www.a.dev',
        'https://x.io/a_b',
        '\n',
      ];
      final random = Random(21);

      for (var run = 0; run < 400; run++) {
        final length = random.nextInt(24);
        final text = List<String>.generate(
          length,
          (_) => alphabet[random.nextInt(alphabet.length)],
        ).join();
        final controller = TypeSetEditingController(text: text);
        addTearDown(controller.dispose);

        final span = await pumpSpan(tester, controller);

        expect(span.toPlainText(), text, reason: text);
      }
    });
  });
}
