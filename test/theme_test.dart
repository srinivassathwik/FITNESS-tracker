import 'dart:math' as math;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/ui/theme.dart';

double lum(Color c) {
  double f(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double contrast(Color a, Color b) {
  final l1 = lum(a), l2 = lum(b);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final e in {'light': Pal.light, 'dark': Pal.dark}.entries) {
    final p = e.value;
    group('${e.key} contrast (WCAG AA 4.5:1)', () {
      for (final bgName in ['bg', 'surface', 'accentSoft']) {
        final bg = {'bg': p.bg, 'surface': p.surface, 'accentSoft': p.accentSoft}[bgName]!;
        for (final fgName in ['text', 'muted', 'accent', 'good', 'warn', 'bad']) {
          if (bgName == 'accentSoft' && (fgName == 'good' || fgName == 'warn' || fgName == 'bad')) continue;
          final fg = {'text': p.text, 'muted': p.muted, 'accent': p.accent, 'good': p.good, 'warn': p.warn, 'bad': p.bad}[fgName]!;
          test('$fgName on $bgName', () {
            expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
          });
        }
      }
      test('text on the main button', () => expect(contrast(p.onAccent, p.accent), greaterThanOrEqualTo(4.5)));
      test('text on the red delete button', () => expect(contrast(p.onBad, p.bad), greaterThanOrEqualTo(4.5)));
    });
  }
}
