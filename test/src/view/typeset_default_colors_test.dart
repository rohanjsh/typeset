import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typeset/typeset.dart';

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);
const _red = Color(0xFFFF0000);

void main() {
  Future<TextStyle> styleOf(
    WidgetTester tester,
    String part, {
    Color textColor = _black,
    TypeSetConfig? config,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DefaultTextStyle(
          style: TextStyle(color: textColor),
          child: TypeSet('https://flutter.dev `code`', config: config),
        ),
      ),
    );
    TextStyle? found;
    tester.widget<RichText>(find.byType(RichText)).text.visitChildren((span) {
      if (span is TextSpan && span.text == part) found = span.style;
      return true;
    });
    return found!;
  }

  testWidgets('links stay readable on light and dark', (tester) async {
    final light = await styleOf(tester, 'https://flutter.dev');
    final dark = await styleOf(
      tester,
      'https://flutter.dev',
      textColor: _white,
    );

    expect(light.color, const Color(0xFF0B57D0));
    expect(dark.color, const Color(0xFF8AB4F8));
  });

  testWidgets('code is tinted with the text color', (tester) async {
    final code = await styleOf(tester, 'code', textColor: _white);

    expect(code.fontFamily, 'Courier');
    expect(code.backgroundColor, _white.withAlpha(0x14));
  });

  testWidgets('fromColors overrides the defaults', (tester) async {
    final link = await styleOf(
      tester,
      'https://flutter.dev',
      config: TypeSetConfig(style: TypeSetStyle.fromColors(link: _red)),
    );

    expect(link.color, _red);
    expect(link.decoration, TextDecoration.underline);
  });

  test('fromColors leaves out what is not given', () {
    expect(TypeSetStyle.fromColors(), const TypeSetStyle());
  });
}
