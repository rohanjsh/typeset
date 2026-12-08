// TypeSet must keep working in apps on the SDK's Material library, which
// Flutter 3.50 deprecates.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typeset/src/runtime.dart';
import 'package:typeset/typeset.dart';

/// A config whose link validator counts how many times text was parsed: the
/// validator runs once per URL candidate, so one parse of a text with one URL
/// is one call.
({TypeSetConfig config, int Function() parses}) _countingConfig() {
  var calls = 0;
  return (
    config: TypeSetConfig(
      autoLinkConfig: TypeSetAutoLinkConfig(
        customValidator: (uri) {
          calls++;
          return true;
        },
      ),
    ),
    parses: () => calls,
  );
}

void main() {
  setUp(TypeSetGlobalConfig.reset);

  group('TypeSetEditingController and the shared cache', () {
    testWidgets('typing does not fill the shared cache with half-typed text',
        (tester) async {
      final cache = TypeSetGlobalConfig.documentCache!
        ..getOrCompile('See you tomorrow', autoLinkConfig: null);
      final controller = TypeSetEditingController(text: 'a');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(home: Material(child: TextField(controller: controller))),
      );

      for (var i = 0; i < 300; i++) {
        controller.text = 'typing $i';
        await tester.pump();
      }

      // Only the message cached before is there; no keystrokes were added.
      expect(cache.size, 1);
      expect(cache.misses, 1);
    });

    testWidgets('a rebuild with the same text does not parse again',
        (tester) async {
      final counting = _countingConfig();
      final controller = TypeSetEditingController(
        text: 'docs at https://flutter.dev',
        config: counting.config,
      );
      addTearDown(controller.dispose);
      final rebuild = ValueNotifier<int>(0);
      addTearDown(rebuild.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: ValueListenableBuilder<int>(
              valueListenable: rebuild,
              builder: (context, _, __) => TextField(controller: controller),
            ),
          ),
        ),
      );
      expect(counting.parses(), 1);

      for (var i = 0; i < 5; i++) {
        rebuild.value++;
        await tester.pump();
      }
      expect(counting.parses(), 1, reason: 'the field reused its own result');

      controller.text = 'docs at https://flutter.dev/x';
      await tester.pump();
      expect(counting.parses(), 2, reason: 'a new text is read once');
    });
  });

  group('TypeSetRuntimeSession', () {
    const config = TypeSetConfig();

    test('uses the shared cache by default', () {
      final cache = TypeSetGlobalConfig.documentCache!;
      final a = TypeSetRuntimeSession();
      final b = TypeSetRuntimeSession();
      addTearDown(a.dispose);
      addTearDown(b.dispose);

      a.render(inputText: 'See you tomorrow', config: config);
      b.render(inputText: 'See you tomorrow', config: config);

      expect(cache.misses, 1);
      expect(cache.hits, 1);
    });

    test('without the shared cache it keeps its own last result only', () {
      final cache = TypeSetGlobalConfig.documentCache!;
      final counting = _countingConfig();
      final session = TypeSetRuntimeSession(useSharedCache: false);
      addTearDown(session.dispose);
      const text = 'docs at https://flutter.dev';

      session
        ..render(inputText: text, config: counting.config)
        ..render(inputText: text, config: counting.config);
      expect(counting.parses(), 1);

      session.render(inputText: '$text/x', config: counting.config);
      expect(counting.parses(), 2);
      expect(cache.size, 0);
      expect(cache.hits + cache.misses, 0);
    });
  });
}
