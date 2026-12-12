import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

// ---------------------------------------------------------------------------
// Backdrop
// ---------------------------------------------------------------------------

/// The lit ink every screen sits on: a vertical ramp with two slow colour
/// blooms behind it, so flat cards have something to be flat against.
class AmbientBackground extends StatelessWidget {
  final Widget child;
  final Color tint;
  const AmbientBackground({super.key, required this.child, this.tint = Fw.teal});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Fw.inkTop, Fw.ink],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
              top: -200, left: -140, child: _Bloom(colour: tint, size: 460)),
          const Positioned(
              top: 60,
              right: -190,
              child: _Bloom(colour: Fw.sky, size: 420, strength: 0.6)),
          child,
        ],
      ),
    );
  }
}

class _Bloom extends StatelessWidget {
  final Color colour;
  final double size;
  final double strength;
  const _Bloom({required this.colour, required this.size, this.strength = 1});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              colour.withValues(alpha: 0.20 * strength),
              colour.withValues(alpha: 0),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Surfaces
// ---------------------------------------------------------------------------

/// The one card in the app. Translucent fill, hairline edge, soft lift.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final Color? glow;
  final Color? border;
  final VoidCallback? onTap;
  final double radius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.gradient,
    this.glow,
    this.border,
    this.onTap,
    this.radius = Fw.radius,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          ...Fw.lift(0.8),
          if (glow != null) ...Fw.glow(glow!, 0.8),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: gradient == null ? Fw.glass : null,
            gradient: gradient,
            borderRadius: r,
            border: Border.all(color: border ?? Fw.hairline),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// A soft rounded square holding a single icon — the app's bullet point.
class GlowIcon extends StatelessWidget {
  final IconData icon;
  final Color colour;
  final double size;
  const GlowIcon(this.icon, {super.key, this.colour = Fw.teal, this.size = 40});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colour.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(size * 0.32),
          border: Border.all(color: colour.withValues(alpha: 0.26)),
        ),
        child: Icon(icon, color: colour, size: size * 0.52),
      );
}

/// Small capsule for a status word, a delta, a tag.
class FwPill extends StatelessWidget {
  final String text;
  final Color colour;
  final IconData? icon;
  final bool solid;
  const FwPill(this.text,
      {super.key, this.colour = Fw.teal, this.icon, this.solid = false});

  @override
  Widget build(BuildContext context) {
    final fg = solid ? Fw.ink : colour;
    return Container(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 8, 4, 10, 4),
      decoration: BoxDecoration(
        color: solid ? colour : colour.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(100),
        border:
            solid ? null : Border.all(color: colour.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? caption;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.caption, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title.toUpperCase(), style: Fw.label),
                  if (caption != null) ...[
                    const SizedBox(height: 4),
                    Text(caption!, style: Fw.small),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Fade-and-rise entrance, offset by position so a page assembles itself.
class Stagger extends StatelessWidget {
  final int index;
  final Widget child;
  const Stagger({super.key, this.index = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final start = math.min(index * 0.06, 0.55);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 820),
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 22 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Numbers
// ---------------------------------------------------------------------------

/// Counts up to its value, and re-counts from wherever it was when it changes.
class AnimatedCount extends StatelessWidget {
  final double? value;
  final String Function(double) format;
  final TextStyle style;
  final Duration duration;
  const AnimatedCount({
    super.key,
    required this.value,
    required this.format,
    required this.style,
    this.duration = Fw.slow,
  });

  @override
  Widget build(BuildContext context) {
    if (value == null) return Text('–', style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value!),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(format(v), style: style),
    );
  }
}

/// The workhorse: label above, big number, unit, optional trailing badge.
class StatTile extends StatelessWidget {
  final String label;
  final double? value;
  final String Function(double)? format;
  final String? literal;
  final String unit;
  final Color colour;
  final IconData? icon;
  final Widget? badge;
  final VoidCallback? onTap;

  const StatTile({
    super.key,
    required this.label,
    this.value,
    this.format,
    this.literal,
    this.unit = '',
    this.colour = Fw.mint,
    this.icon,
    this.badge,
    this.onTap,
  });

  String _show(double v) =>
      format == null ? v.toStringAsFixed(1) : format!(v);

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: colour.withValues(alpha: 0.9)),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(label.toUpperCase(),
                    overflow: TextOverflow.ellipsis, style: Fw.label),
              ),
              if (badge != null) badge!,
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: literal != null
                    ? Text(literal!,
                        overflow: TextOverflow.ellipsis,
                        style: Fw.display(27, color: colour))
                    : AnimatedCount(
                        value: value,
                        format: _show,
                        style: Fw.display(27, color: colour),
                      ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(unit,
                    style: const TextStyle(
                        color: Fw.faint,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Label / value line, the body of every detail sheet.
class KV extends StatelessWidget {
  final String label;
  final String value;
  final String? caption;
  final Color? valueColour;
  const KV(this.label, this.value, {super.key, this.caption, this.valueColour});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(label, style: Fw.body)),
                const SizedBox(width: 14),
                Flexible(
                  child: Text(value,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: valueColour ?? Fw.text,
                      )),
                ),
              ],
            ),
            if (caption != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(caption!,
                    style: const TextStyle(color: Fw.faint, fontSize: 11.5)),
              ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// The gauge
// ---------------------------------------------------------------------------

/// The dashboard's centrepiece: a 240° instrument sweep with the figure
/// counting up inside it as the ring fills.
class GaugeRing extends StatelessWidget {
  final double? value;
  final double min;
  final double max;
  final String unit;
  final String caption;
  final double size;
  final double thickness;
  final String Function(double)? format;

  const GaugeRing({
    super.key,
    required this.value,
    this.min = 0,
    this.max = 60,
    this.unit = 'mpg',
    this.caption = '',
    this.size = 230,
    this.thickness = 16,
    this.format,
  });

  String _show(double x) =>
      format == null ? x.toStringAsFixed(1) : format!(x);

  @override
  Widget build(BuildContext context) {
    final v = value;
    final frac =
        v == null ? 0.0 : ((v - min) / (max - min)).clamp(0.0, 1.0).toDouble();

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: frac),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => SizedBox(
        width: size,
        height: size * 0.86,
        child: CustomPaint(
          painter: _GaugePainter(t: t, thickness: thickness, live: v != null),
          child: Align(
            alignment: const Alignment(0, 0.16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(v == null ? '–' : _show(min + (max - min) * t),
                        style:
                            Fw.display(size * 0.235, weight: FontWeight.w800)),
                    if (unit.isNotEmpty) ...[
                      const SizedBox(width: 5),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(unit,
                            style: const TextStyle(
                                color: Fw.dim,
                                fontSize: 14,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(caption.toUpperCase(), style: Fw.label),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double t;
  final double thickness;
  final bool live;
  _GaugePainter({required this.t, required this.thickness, required this.live});

  static const _start = math.pi * 150 / 180; // 150°, bottom-left
  static const _sweep = math.pi * 240 / 180; // 240° clockwise

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height / 0.86) / 2 - thickness / 2 - 8;
    if (r <= 0) return;
    final c = Offset(size.width / 2, r + thickness / 2 + 8);
    final rect = Rect.fromCircle(center: c, radius: r);

    // ticks, just inside the ring
    const n = 25;
    for (var i = 0; i <= n; i++) {
      final a = _start + _sweep * (i / n);
      final major = i % 5 == 0;
      final inner = r - thickness / 2 - (major ? 13 : 8);
      final outer = r - thickness / 2 - 4;
      canvas.drawLine(
        c + Offset(math.cos(a) * inner, math.sin(a) * inner),
        c + Offset(math.cos(a) * outer, math.sin(a) * outer),
        Paint()
          ..color = major ? Fw.hairlineHi : Fw.hairline
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // track
    canvas.drawArc(
      rect,
      _start,
      _sweep,
      false,
      Paint()
        ..color = Fw.glassHi
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );

    if (!live || t <= 0.001) return;

    final shader = SweepGradient(
      startAngle: _start,
      endAngle: _start + _sweep,
      colors: const [Fw.mint, Fw.teal, Fw.cyan, Fw.sky],
      stops: const [0, 0.42, 0.74, 1],
    ).createShader(rect);

    // glow pass, then the ring itself
    canvas.drawArc(
      rect,
      _start,
      _sweep * t,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawArc(
      rect,
      _start,
      _sweep * t,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );

    // bright tip, like a needle head
    final a = _start + _sweep * t;
    final tip = c + Offset(math.cos(a) * r, math.sin(a) * r);
    canvas.drawCircle(
        tip, thickness * 0.62, Paint()..color = Fw.ink.withValues(alpha: 0.9));
    canvas.drawCircle(tip, thickness * 0.34, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.t != t || old.live != live || old.thickness != thickness;
}

// ---------------------------------------------------------------------------
// The chart
// ---------------------------------------------------------------------------

/// Smoothed area chart that draws itself in from the left.
class AreaChart extends StatelessWidget {
  final List<double> data;
  final double height;
  final String? caption;
  final Color from;
  final Color to;

  const AreaChart({
    super.key,
    required this.data,
    this.height = 170,
    this.caption,
    this.from = Fw.mint,
    this.to = Fw.sky,
  });

  @override
  Widget build(BuildContext context) {
    if (data.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text('Not enough history yet.',
              style: Fw.body, textAlign: TextAlign.center),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: height,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1250),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => CustomPaint(
              painter: _AreaPainter(data: data, t: t, from: from, to: to),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 10),
          Text(caption!, style: Fw.small),
        ],
      ],
    );
  }
}

class _AreaPainter extends CustomPainter {
  final List<double> data;
  final double t;
  final Color from;
  final Color to;
  _AreaPainter({
    required this.data,
    required this.t,
    required this.from,
    required this.to,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padL = 38.0, padR = 6.0, padT = 14.0, padB = 10.0;
    final w = size.width - padL - padR;
    final h = size.height - padT - padB;
    if (w <= 0 || h <= 0 || data.length < 2) return;

    var lo = data.reduce(math.min);
    var hi = data.reduce(math.max);
    if (hi - lo < 1) {
      hi += 1;
      lo -= 1;
    }
    final headroom = (hi - lo) * 0.14;
    lo -= headroom;
    hi += headroom;
    final range = hi - lo;

    // grid + y labels
    final grid = Paint()
      ..color = Fw.hairline
      ..strokeWidth = 1;
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var g = 0; g <= 2; g++) {
      final v = lo + range * (g / 2);
      final y = padT + h * (1 - (v - lo) / range);
      canvas.drawLine(Offset(padL, y), Offset(size.width - padR, y), grid);
      tp.text = TextSpan(
          text: v.toStringAsFixed(0),
          style: const TextStyle(color: Fw.faint, fontSize: 10.5));
      tp.layout();
      tp.paint(canvas, Offset(padL - tp.width - 8, y - tp.height / 2));
    }

    Offset at(int i) => Offset(
          padL + w * (i / (data.length - 1)),
          padT + h * (1 - (data[i] - lo) / range),
        );

    // midpoint-quadratic smoothing: calm curve, no overshoot past the data
    final pts = [for (var i = 0; i < data.length; i++) at(i)];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i], b = pts[i + 1];
      line.quadraticBezierTo(a.dx, a.dy, (a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    }
    line.lineTo(pts.last.dx, pts.last.dy);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, padL + w * t, size.height));

    final fill = Path.from(line)
      ..lineTo(pts.last.dx, padT + h)
      ..lineTo(pts.first.dx, padT + h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            from.withValues(alpha: 0.32),
            from.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(padL, padT, w, h)),
    );

    final lineShader = LinearGradient(colors: [from, to])
        .createShader(Rect.fromLTWH(padL, padT, w, h));
    Paint strokePaint({MaskFilter? blur}) => Paint()
      ..shader = lineShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = blur;
    canvas.drawPath(line,
        strokePaint(blur: const MaskFilter.blur(BlurStyle.normal, 9)));
    canvas.drawPath(line, strokePaint());
    canvas.restore();

    // the latest reading, once the line has reached it
    if (t > 0.985) {
      final last = pts.last;
      canvas.drawCircle(last, 7, Paint()..color = to.withValues(alpha: 0.25));
      canvas.drawCircle(last, 4.2, Paint()..color = Fw.ink);
      canvas.drawCircle(
          last,
          4.2,
          Paint()
            ..color = to
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4);
    }
  }

  @override
  bool shouldRepaint(covariant _AreaPainter old) =>
      old.t != t || old.data != data;
}

/// Two-tone proportion bar — city vs highway, pumped vs burned.
class SplitBar extends StatelessWidget {
  final double a;
  final double b;
  final String labelA;
  final String labelB;
  final Color colourA;
  final Color colourB;

  const SplitBar({
    super.key,
    required this.a,
    required this.b,
    required this.labelA,
    required this.labelB,
    this.colourA = Fw.teal,
    this.colourB = Fw.violet,
  });

  @override
  Widget build(BuildContext context) {
    final total = a + b;
    final fa = total <= 0 ? 0.5 : a / total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: fa),
          duration: Fw.med,
          curve: Curves.easeOutCubic,
          builder: (context, f, _) => SizedBox(
            height: 10,
            child: Row(children: [
              Expanded(
                flex: math.max((f * 1000).round(), 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: colourA,
                      borderRadius: BorderRadius.circular(100)),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: math.max(((1 - f) * 1000).round(), 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: colourB,
                      borderRadius: BorderRadius.circular(100)),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          _dot(colourA, labelA),
          const Spacer(),
          _dot(colourB, labelB),
        ]),
      ],
    );
  }

  Widget _dot(Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 7),
          Text(label, style: const TextStyle(color: Fw.dim, fontSize: 12.5)),
        ],
      );
}

// ---------------------------------------------------------------------------
// Controls
// ---------------------------------------------------------------------------

class GradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final bool expand;
  final bool busy;

  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.gradient = Fw.accent,
    this.expand = true,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final body = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const SizedBox(
            width: 17,
            height: 17,
            child: CircularProgressIndicator(strokeWidth: 2.2, color: Fw.ink),
          )
        else if (icon != null)
          Icon(icon, size: 19, color: Fw.ink),
        if (busy || icon != null) const SizedBox(width: 9),
        Flexible(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Fw.ink, fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ],
    );

    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Fw.radiusSm),
          boxShadow: enabled ? Fw.glow(gradient.colors.last, 0.7) : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Fw.radiusSm),
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: gradient),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled ? onPressed : null,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                  child: body,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;
  final Color colour;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.colour = Fw.teal,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding:
              EdgeInsets.fromLTRB(36, 24, 36, 120 + Fw.bottomInset(context)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colour.withValues(alpha: 0.10),
                  border: Border.all(color: colour.withValues(alpha: 0.24)),
                  boxShadow: Fw.glow(colour, 0.5),
                ),
                child: Icon(icon, size: 38, color: colour),
              ),
              const SizedBox(height: 22),
              Text(title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Text(body, textAlign: TextAlign.center, style: Fw.body),
              if (action != null) ...[
                const SizedBox(height: 24),
                action!,
              ],
            ],
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

class FwNavItem {
  final IconData icon;
  final IconData active;
  final String label;
  final bool dot;
  const FwNavItem(this.icon, this.active, this.label, {this.dot = false});
}

/// A floating pill bar. The selected item grows a gradient capsule and reveals
/// its label; the rest stay quiet icons.
class FwNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final List<FwNavItem> items;
  const FwNavBar({
    super.key,
    required this.index,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    // The whole system inset, not a fraction of it: with edge-to-edge on,
    // a three-button navigation bar is ~48dp and will happily draw over us.
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, 10 + Fw.bottomInset(context)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: Fw.lift(1.2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xF20C141C),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Fw.hairline),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < items.length; i++)
                  _item(i, items[i], i == index),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, FwNavItem item, bool on) {
    return Semantics(
      selected: on,
      button: true,
      label: item.label,
      child: InkWell(
        onTap: () => onTap(i),
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: Fw.fast,
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(horizontal: on ? 13 : 11, vertical: 9),
          decoration: BoxDecoration(
            gradient: on ? Fw.accent : null,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(on ? item.active : item.icon,
                      size: 21, color: on ? Fw.ink : Fw.dim),
                  if (item.dot && !on)
                    Positioned(
                      right: -2,
                      top: -1,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                            color: Fw.mint, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
              AnimatedSize(
                duration: Fw.fast,
                curve: Curves.easeOutCubic,
                child: on
                    ? Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: Text(item.label,
                            style: const TextStyle(
                                color: Fw.ink,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800)),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheets & dialogs
// ---------------------------------------------------------------------------

/// Every bottom sheet in the app, with the same height cap and chrome.
Future<T?> fwSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xFF0B1219),
    // `useSafeArea: true` wraps the sheet in SafeArea(bottom: false) — it
    // guards the notch and leaves the bottom to us, which is exactly where
    // a sheet's primary button lives. Pad it here so no sheet has to remember.
    builder: (context) => ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      child: Padding(
        padding: EdgeInsets.only(bottom: Fw.bottomInset(context)),
        child: child,
      ),
    ),
  );
}

Future<bool> fwConfirm(
  BuildContext context, {
  required String title,
  required String body,
  String confirm = 'Confirm',
  String cancel = 'Cancel',
  bool destructive = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF111A23),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(title, style: Theme.of(c).textTheme.titleLarge),
      content: Text(body, style: Fw.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          style: TextButton.styleFrom(foregroundColor: Fw.dim),
          child: Text(cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? Fw.rose : Fw.teal,
            foregroundColor: destructive
                ? const Color(0xFF3F0A14)
                : const Color(0xFF00201C),
          ),
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok == true;
}
