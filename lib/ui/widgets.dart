import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Rounded card. Light theme: soft shadow, no border. Dark theme: hairline.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final body = Padding(padding: padding, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: dark
            ? null
            : const [
                BoxShadow(color: Color(0x0F0B3B36), blurRadius: 24, offset: Offset(0, 8)),
                BoxShadow(color: Color(0x0A0B3B36), blurRadius: 4, offset: Offset(0, 1)),
              ],
      ),
      child: Material(
        color: p.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: dark ? BorderSide(color: p.line) : BorderSide.none,
        ),
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// Section heading used above groups of cards.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Row(children: [
        Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text))),
        ?trailing,
      ]),
    );
  }
}

/// Small tinted tile: coloured icon chip, big number, caption.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.color, required this.value, required this.unit});
  final IconData icon;
  final Color color;
  final String value, unit;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: p.text, height: 1.1)),
        ),
        const SizedBox(height: 2),
        Text(unit, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// Used for loading problems and other errors. Always offers a way forward.
class ErrorCard extends StatelessWidget {
  const ErrorCard({super.key, required this.title, required this.message, this.actionLabel, this.onAction});
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.bad.withValues(alpha: 0.6), width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.error_outline, color: p.bad),
            const SizedBox(width: 8),
            Expanded(
                child: Text(title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text))),
          ]),
          const SizedBox(height: 8),
          Text(message, style: TextStyle(color: p.muted, height: 1.4)),
          if (onAction != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel ?? 'Try again')),
          ],
        ]),
      ),
    );
  }
}

/// Friendly card for screens that have no data yet.
class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key, required this.icon, required this.title, required this.message, this.actionLabel, this.onAction});
  final IconData icon;
  final String title, message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [p.accentSoft, p.accent.withValues(alpha: 0.22)]),
              shape: BoxShape.circle),
          child: Icon(icon, color: p.accent, size: 32),
        ),
        const SizedBox(height: 12),
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: TextStyle(color: p.muted, height: 1.4)),
        if (onAction != null) ...[
          const SizedBox(height: 14),
          FilledButton(onPressed: onAction, child: Text(actionLabel ?? 'Continue')),
        ],
      ]),
    );
  }
}

/// Small pill with an icon and text, used for accuracy and status.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.icon, required this.text, this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = color ?? p.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: c),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

String fmtInt(num n) {
  final s = n.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0 && s[i - 1] != '-') b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

// ---------------------------------------------------------------------------
// Progress ring
// ---------------------------------------------------------------------------
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.progress, required this.size, required this.child, this.color, this.track, this.thickness = 0.085});
  final double progress; // 0..1 (values above 1 show a full ring)
  final double size;
  final Widget child;
  final Color? color, track; // default: theme accent on soft accent
  final double thickness; // share of the size

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(progress.isFinite ? progress.clamp(0.0, 1.0) : 0, color ?? p.accent, track ?? p.accentSoft, thickness),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.color, this.track, this.thickness);
  final double progress, thickness;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * thickness;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    if (progress > 0) {
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, base..color = color);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) =>
      o.progress != progress || o.color != color || o.track != track || o.thickness != thickness;
}

// ---------------------------------------------------------------------------
// Bar chart
// ---------------------------------------------------------------------------
class Bar {
  const Bar(this.label, this.value, {this.detail});
  final String label; // short label under the bar
  final double value;
  final String? detail; // text for the selected-bar readout
}

class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.bars,
    this.goal,
    this.goalLabel = 'Goal',
    this.height = 180,
    this.unit = '',
    this.labelEvery = 1,
    this.highlightLast = true,
    this.color,
    required this.semanticsLabel,
  });
  final List<Bar> bars;
  final double? goal;
  final String goalLabel;
  final double height;
  final String unit;
  final int labelEvery;
  final bool highlightLast;
  final Color? color; // default: theme accent
  final String semanticsLabel;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? selected;

  @override
  void didUpdateWidget(BarChart old) {
    super.didUpdateWidget(old);
    if (selected != null && selected! >= widget.bars.length) selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final bars = widget.bars;
    final sel = selected;
    final readout = sel == null
        ? ' '
        : (bars[sel].detail ?? '${bars[sel].label}: ${fmtInt(bars[sel].value)}${widget.unit}');
    return Semantics(
      label: widget.semanticsLabel,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (widget.goal != null) ...[
            Container(width: 14, height: 2, color: p.warn),
            const SizedBox(width: 6),
            Text('${widget.goalLabel} ${fmtInt(widget.goal!)}${widget.unit}',
                style: TextStyle(color: p.muted, fontSize: 12)),
            const SizedBox(width: 12),
          ],
          Expanded(
              child: Text(readout,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, c) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              if (bars.isEmpty) return;
              final slot = c.maxWidth / bars.length;
              setState(() => selected = (d.localPosition.dx / slot).floor().clamp(0, bars.length - 1));
            },
            child: SizedBox(
              height: widget.height,
              width: double.infinity,
              child: CustomPaint(
                painter: _BarPainter(
                  bars: bars,
                  goal: widget.goal,
                  selected: sel,
                  labelEvery: widget.labelEvery,
                  highlightLast: widget.highlightLast,
                  bar: widget.color ?? p.accent,
                  dim: (widget.color ?? p.accent).withValues(alpha: 0.45),
                  goalColor: p.warn,
                  grid: p.line,
                  labelColor: p.muted,
                  surface: p.surface,
                ),
              ),
            ),
          );
        }),
      ]),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.bars,
    required this.goal,
    required this.selected,
    required this.labelEvery,
    required this.highlightLast,
    required this.bar,
    required this.dim,
    required this.goalColor,
    required this.grid,
    required this.labelColor,
    required this.surface,
  });
  final List<Bar> bars;
  final double? goal;
  final int? selected;
  final int labelEvery;
  final bool highlightLast;
  final Color bar, dim, goalColor, grid, labelColor, surface;

  @override
  void paint(Canvas canvas, Size size) {
    const labelH = 22.0;
    final plotH = size.height - labelH;
    var maxV = 1.0;
    for (final b in bars) {
      if (b.value.isFinite) maxV = math.max(maxV, b.value);
    }
    if (goal != null) maxV = math.max(maxV, goal!);
    maxV *= 1.08;

    // faint guide lines (three steps) and the baseline
    for (var g = 1; g <= 3; g++) {
      final gy = plotH - plotH * g / 3 / 1.0 * 0.92;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy),
          Paint()..color = grid.withValues(alpha: 0.55)..strokeWidth = 1);
    }
    canvas.drawLine(Offset(0, plotH), Offset(size.width, plotH),
        Paint()..color = grid..strokeWidth = 1.5);

    if (bars.isEmpty) return;
    final slot = size.width / bars.length;
    final barW = math.min(slot * 0.58, 30.0);

    for (var i = 0; i < bars.length; i++) {
      final v = bars[i].value.isFinite ? bars[i].value : 0.0;
      final h = v <= 0 ? 0.0 : math.max(3.0, plotH * v / maxV);
      final cx = slot * i + slot / 2;
      final isLast = highlightLast && i == bars.length - 1;
      final isSel = selected == i;
      final color = (isSel || isLast || selected == null && !highlightLast) ? bar : dim;
      if (h > 0) {
        final rect = Rect.fromLTWH(cx - barW / 2, plotH - h, barW, h);
        final rad = Radius.circular(math.min(10.0, barW / 2));
        final r = RRect.fromRectAndCorners(rect,
            topLeft: rad, topRight: rad, bottomLeft: const Radius.circular(3), bottomRight: const Radius.circular(3));
        final strong = color == bar;
        canvas.drawRRect(
            r,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [strong ? bar : dim, strong ? bar.withValues(alpha: 0.72) : dim.withValues(alpha: 0.7)],
              ).createShader(rect));
      }
      if (i % labelEvery == 0 || i == bars.length - 1 && labelEvery == 1) {
        final tp = TextPainter(
          text: TextSpan(text: bars[i].label, style: TextStyle(fontFamily: kFont, color: labelColor, fontSize: 11, fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: slot * labelEvery);
        tp.paint(canvas, Offset(cx - tp.width / 2, plotH + 6));
      }
    }

    // goal line drawn last so it is visible over the bars
    if (goal != null) {
      final y = plotH - plotH * goal! / maxV;
      final paint = Paint()..color = goalColor..strokeWidth = 1.5;
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 6, size.width), y), paint);
        x += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) => true;
}

// ---------------------------------------------------------------------------
// Route (no map tiles: works fully offline)
// ---------------------------------------------------------------------------
class RouteView extends StatelessWidget {
  const RouteView({super.key, required this.route, this.height = 160});
  final List<List<double>> route;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Semantics(
      label: 'Route you walked, drawn without a map',
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
            color: p.accentSoft, borderRadius: BorderRadius.circular(16)),
        child: route.length < 2
            ? Center(child: Text('Not enough GPS points to draw a route', style: TextStyle(color: p.muted)))
            : CustomPaint(painter: _RoutePainter(route, p.accent, p.surface)),
      ),
    );
  }
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.route, this.color, this.dot);
  final List<List<double>> route;
  final Color color, dot;

  @override
  void paint(Canvas canvas, Size size) {
    var minLat = 90.0, maxLat = -90.0, minLon = 180.0, maxLon = -180.0;
    for (final r in route) {
      minLat = math.min(minLat, r[0]);
      maxLat = math.max(maxLat, r[0]);
      minLon = math.min(minLon, r[1]);
      maxLon = math.max(maxLon, r[1]);
    }
    final midLat = (minLat + maxLat) / 2;
    final lonScale = math.cos(midLat * math.pi / 180); // keep real proportions
    final w = math.max((maxLon - minLon) * lonScale, 1e-6);
    final h = math.max(maxLat - minLat, 1e-6);
    const pad = 20.0;
    final scale = math.min((size.width - 2 * pad) / w, (size.height - 2 * pad) / h);
    final offX = (size.width - w * scale) / 2;
    final offY = (size.height - h * scale) / 2;
    Offset pt(List<double> r) =>
        Offset(offX + (r[1] - minLon) * lonScale * scale, size.height - offY - (r[0] - minLat) * scale);
    final path = Path()..moveTo(pt(route.first).dx, pt(route.first).dy);
    for (final r in route.skip(1)) {
      path.lineTo(pt(r).dx, pt(r).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(pt(route.first), 7, Paint()..color = dot);
    canvas.drawCircle(pt(route.first), 5, Paint()..color = color);
    canvas.drawCircle(pt(route.last), 7, Paint()..color = color);
    canvas.drawCircle(pt(route.last), 3, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_RoutePainter o) => o.route != route;
}

// ---------------------------------------------------------------------------
// Logo (same geometry as the launcher icon)
// ---------------------------------------------------------------------------
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 72});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
      label: 'NadavaRa logo',
      child: SizedBox(width: size, height: size, child: CustomPaint(painter: LogoPainter())));
}

class LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final rr = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, s, s), Radius.circular(s * 0.22));
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF14958B), Color(0xFF0B5A54)],
          ).createShader(Rect.fromLTWH(0, 0, s, s)));
    final ring = Rect.fromCircle(center: Offset(s / 2, s / 2), radius: s * 0.30);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(ring, 0, math.pi * 2, false, stroke..color = const Color(0x40FFFFFF));
    canvas.drawArc(ring, -math.pi / 2, math.pi * 1.5, false, stroke..color = const Color(0xFFFFFFFF));
    final white = Paint()..color = const Color(0xFFFFFFFF);
    void foot(double cx, double cy) {
      canvas.save();
      canvas.translate(s * cx, s * cy);
      canvas.rotate(-0.21);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: s * 0.10, height: s * 0.15), white);
      canvas.drawCircle(Offset(0, s * 0.11), s * 0.042, white);
      canvas.restore();
    }

    foot(0.43, 0.545);
    foot(0.575, 0.445);
  }

  @override
  bool shouldRepaint(LogoPainter o) => false;
}

/// Brings new content in with a short fade and an 8 px rise (200 ms, ease-out).
/// Shows it at once when the phone is set to reduce animations.
class Appear extends StatelessWidget {
  const Appear({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, child) =>
          Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: child)),
    );
  }
}
