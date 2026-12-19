import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Motion used across the app. Everything here is short, runs once, and is
/// skipped when the phone asks for less motion (accessibility setting).

const motionFast = Duration(milliseconds: 180);
const motionMedium = Duration(milliseconds: 320);
const motionSlow = Duration(milliseconds: 520);

/// True when the system asks for reduced motion.
bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Fades and slides a list item in; items further down start a bit later,
/// so a list "flows" in. Only animates the first time it's built.
class EntranceAnimation extends StatefulWidget {
  const EntranceAnimation({super.key, this.index = 0, required this.child});

  /// Position in the list; caps at 8 so long lists don't wait.
  final int index;
  final Widget child;

  @override
  State<EntranceAnimation> createState() => _EntranceAnimationState();
}

class _EntranceAnimationState extends State<EntranceAnimation> with SingleTickerProviderStateMixin {
  static const _step = 45;
  late final int _delay = math.min(widget.index, 8) * _step;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: motionMedium.inMilliseconds + _delay),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _controller,
    curve: Interval(_delay / _controller.duration!.inMilliseconds, 1, curve: Curves.easeOutCubic),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isDismissed) {
      reduceMotion(context) ? _controller.value = 1 : _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _t.value,
      child: Transform.translate(offset: Offset(0, 24 * (1 - _t.value)), child: child),
    ),
  );
}

/// IndexedStack for bottom-navigation tabs: tabs keep their state, and the
/// newly selected one fades and rises in.
class FadeIndexedStack extends StatefulWidget {
  const FadeIndexedStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: motionMedium, value: 1);

  @override
  void didUpdateWidget(FadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index && !reduceMotion(context)) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: t,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.015), end: Offset.zero).animate(t),
        child: IndexedStack(index: widget.index, children: widget.children),
      ),
    );
  }
}

/// A number that counts up to [value] (streak, totals).
class CountUpText extends StatelessWidget {
  const CountUpText(this.value, {super.key, required this.builder, this.style});

  final int value;

  /// Turns the current number into the text, e.g. "12 days".
  final String Function(int value) builder;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => reduceMotion(context)
      ? Text(builder(value), style: style)
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: value.toDouble()),
          duration: Duration(milliseconds: math.min(400 + value * 40, 1200)),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Text(builder(v.round()), style: style),
        );
}

/// Gives [child] a springy "pop" each time [trigger] changes to true, e.g.
/// a tick when a set or a meal is done.
class PopOnChange extends StatefulWidget {
  const PopOnChange({super.key, required this.trigger, required this.child});

  final bool trigger;
  final Widget child;

  @override
  State<PopOnChange> createState() => _PopOnChangeState();
}

class _PopOnChangeState extends State<PopOnChange> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: motionSlow, value: 1);
  late final Animation<double> _scale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.3).chain(CurveTween(curve: Curves.easeOut)), weight: 35),
    TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0).chain(CurveTween(curve: Curves.elasticOut)), weight: 65),
  ]).animate(_controller);

  @override
  void didUpdateWidget(PopOnChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger && !oldWidget.trigger && !reduceMotion(context)) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: _scale, child: widget.child);
}

/// A flame (or any icon) that breathes a few times and then rests.
class PulsingIcon extends StatefulWidget {
  const PulsingIcon(this.icon, {super.key, this.color, this.size, this.pulses = 3});

  final IconData icon;
  final Color? color;
  final double? size;
  final int pulses;

  @override
  State<PulsingIcon> createState() => _PulsingIconState();
}

class _PulsingIconState extends State<PulsingIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 900 * widget.pulses),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isDismissed && !reduceMotion(context)) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) {
      // 0 → 1 → 0 per pulse.
      final wave = math.sin(_controller.value * widget.pulses * math.pi).abs();
      return Transform.scale(scale: 1 + 0.14 * wave, child: child);
    },
    child: Icon(widget.icon, color: widget.color, size: widget.size),
  );
}

/// Confetti and a short message over the whole app, for a finished workout
/// or all meals done. Doesn't block taps and removes itself.
void celebrate(BuildContext context, {required String message, IconData icon = Icons.emoji_events}) {
  if (reduceMotion(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Celebration(message: message, icon: icon, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

class _Celebration extends StatefulWidget {
  const _Celebration({required this.message, required this.icon, required this.onDone});

  final String message;
  final IconData icon;
  final VoidCallback onDone;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  final _pieces = _Confetti.random(math.Random());

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          // The badge pops in, holds, then fades out.
          final badgeIn = Curves.elasticOut.transform((t / 0.3).clamp(0, 1));
          final badgeOut = 1 - Curves.easeIn.transform(((t - 0.75) / 0.25).clamp(0, 1));
          return Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _ConfettiPainter(_pieces, t)),
              Center(
                child: Opacity(
                  opacity: badgeOut,
                  child: Transform.scale(
                    scale: badgeIn,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 32),
                      child: Material(
                        color: scheme.surface,
                        elevation: 8,
                        shadowColor: scheme.shadow.withValues(alpha: 0.4),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(widget.icon, size: 56, color: const Color(0xFFFFB300)),
                              const SizedBox(height: 8),
                              Text(widget.message, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Confetti {
  _Confetti(this.x, this.vx, this.vy, this.spin, this.color, this.size);

  final double x, vx, vy, spin, size;
  final Color color;

  static const _colors = [Color(0xFF2BD47D), Color(0xFF1D4F8F), Color(0xFFFFB300), Color(0xFFFF5A5F), Color(0xFF9CC2FF)];

  static List<_Confetti> random(math.Random r) => [
    for (var i = 0; i < 70; i++)
      _Confetti(
        r.nextDouble(),
        (r.nextDouble() - 0.5) * 0.6,
        -0.6 - r.nextDouble() * 0.7,
        (r.nextDouble() - 0.5) * 20,
        _colors[r.nextInt(_colors.length)],
        6 + r.nextDouble() * 6,
      ),
  ];
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);

  final List<_Confetti> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final fade = 1 - ((t - 0.7) / 0.3).clamp(0.0, 1.0);
    for (final p in pieces) {
      // Thrown up from the bottom, then falling with gravity.
      final x = (p.x + p.vx * t) * size.width;
      final y = size.height * (1.05 + p.vy * 2.2 * t + 2.0 * t * t);
      paint.color = p.color.withValues(alpha: fade);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.spin * t)
        ..drawRect(Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6), paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
