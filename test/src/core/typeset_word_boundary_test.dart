import 'package:flutter_test/flutter_test.dart';
import 'package:typeset/typeset.dart';

void main() {
  group('markers inside a word', () {
    for (final text in const [
      'snake_case_name',
      'my__dunder__name',
      '2*3*4',
      'a~b~c',
      'file_v2_final.png',
      '@john_doe_99',
      'café_au_lait',
      'नाम_x_',
      '𝐀_b_',
      '*not closed*here',
      'not*opened*',
    ]) {
      test('stay literal in "$text"', () => expect(text.plainText, text));
    }
  });

  group('markers at a word boundary', () {
    const cases = {
      '*bold*': 'bold',
      '(*bold*), "_italic_"!': '(bold), "italic"!',
      '*_both_*': 'both',
      '_snake_case_': 'snake_case',
      '*2*3*': '2*3',
      '😀*bold*😀': '😀bold😀',
      '❤️*bold*': '❤️bold',
      '这是*重要*的': '这是重要的',
      'これは*重要*です': 'これは重要です',
      'コーヒー*です*': 'コーヒーです',
      '*중요*한': '중요한',
      'ดี*มาก*เลย': 'ดีมากเลย',
    };
    cases.forEach((input, expected) {
      test('format "$input"', () => expect(input.plainText, expected));
    });
  });
}
