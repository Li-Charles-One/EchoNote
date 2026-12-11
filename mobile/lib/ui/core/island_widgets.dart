import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design_tokens.dart';

enum IslandCircleVariant {
  neutral,
  bookmark,
  stop,
}

/// Signature Obsidian Island circular tinted action button (>= 52dp touch target).
class IslandTintedCircleButton extends StatefulWidget {
  const IslandTintedCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.variant = IslandCircleVariant.neutral,
    this.size = 56,
    this.iconSize = 24,
    this.microLabel,
    this.enabled = true,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final IslandCircleVariant variant;
  final double size;
  final double iconSize;
  final String? microLabel;
  final bool enabled;

  @override
  State<IslandTintedCircleButton> createState() =>
      _IslandTintedCircleButtonState();
}

class _IslandTintedCircleButtonState extends State<IslandTintedCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disableAnim = MediaQuery.of(context).disableAnimations;
    final (bg, fg) = switch (widget.variant) {
      IslandCircleVariant.neutral => (
        EchoColors.islandBtnNeutralBg,
        EchoColors.islandBtnNeutralFg,
      ),
      IslandCircleVariant.bookmark => (
        EchoColors.islandBtnBookmarkBg,
        EchoColors.islandBtnBookmarkFg,
      ),
      IslandCircleVariant.stop => (
        EchoColors.islandBtnStopBg,
        EchoColors.islandBtnStopFg,
      ),
    };

    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: widget.enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: (!disableAnim && _pressed) ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.4,
            child: Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, color: fg, size: widget.iconSize),
                  if (widget.microLabel != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      widget.microLabel!,
                      style: TextStyle(
                        color: fg,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Twin symmetric vertical precision micro-tick gauge (directly echoing
/// user reference image 1 & approved island-nano3-2-recording.jpg).
class PrecisionLevelGauge extends StatelessWidget {
  const PrecisionLevelGauge({
    super.key,
    required this.level,
    required this.centerLabel,
    this.isActive = true,
  });

  final double level; // 0.0..1.0
  final String centerLabel;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      height: 68,
      child: CustomPaint(
        painter: _PrecisionLevelGaugePainter(
          level: isActive ? level.clamp(0.0, 1.0) : 0.0,
          isActive: isActive,
        ),
        child: Center(
          child: Text(
            centerLabel,
            style: const TextStyle(
              color: EchoColors.islandText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _PrecisionLevelGaugePainter extends CustomPainter {
  const _PrecisionLevelGaugePainter({
    required this.level,
    required this.isActive,
  });

  final double level;
  final bool isActive;

  @override
  void paint(Canvas canvas, Size size) {
    const tickCount = 11;
    final centerIdx = tickCount ~/ 2;
    final stepY = size.height / (tickCount - 1);
    final activeSpan = (level * centerIdx).round();

    for (final isLeft in [true, false]) {
      final baseX = isLeft ? 10.0 : size.width - 10.0;
      for (var i = 0; i < tickCount; i++) {
        final y = i * stepY;
        final dist = (i - centerIdx).abs();
        final isCenter = i == centerIdx;
        final isLit = isActive && dist <= activeSpan && (level > 0.04 || isCenter);

        final tickWidth = isCenter ? 14.0 : (dist.isEven ? 9.0 : 6.0);
        final paint = Paint()
          ..strokeWidth = isCenter ? 1.8 : 1.2
          ..strokeCap = StrokeCap.round
          ..color = isCenter
              ? (isActive
                    ? EchoColors.statusRecording
                    : EchoColors.islandTextMuted)
              : (isLit
                    ? const Color(0xFFD1D1D6)
                    : const Color(0xFF3A3A3C));

        final startX = isLeft ? baseX : baseX - tickWidth;
        final endX = isLeft ? baseX + tickWidth : baseX;
        canvas.drawLine(Offset(startX, y), Offset(endX, y), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PrecisionLevelGaugePainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.isActive != isActive;
}

/// Subtle decorative / reactive horizontal micro-tick waveform strip used inside
/// the floating Obsidian launcher pill.
class LauncherTickWave extends StatelessWidget {
  const LauncherTickWave({
    super.key,
    this.level = 0.0,
    this.isRecording = false,
  });

  final double level;
  final bool isRecording;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: CustomPaint(
        painter: _LauncherTickWavePainter(
          level: level,
          isRecording: isRecording,
        ),
        size: const Size(double.infinity, 26),
      ),
    );
  }
}

class _LauncherTickWavePainter extends CustomPainter {
  const _LauncherTickWavePainter({
    required this.level,
    required this.isRecording,
  });

  final double level;
  final bool isRecording;

  static const _pattern = [
    0.22, 0.35, 0.18, 0.55, 0.28, 0.72, 0.42, 0.90, 0.48, 0.68, 0.30,
    0.80, 0.44, 0.58, 0.25, 0.76, 0.38, 0.50, 0.22, 0.36, 0.18,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final count = _pattern.length;
    final spacing = size.width / (count + 1);
    final midY = size.height / 2;

    for (var i = 0; i < count; i++) {
      final x = spacing * (i + 1);
      final baseFactor = _pattern[i];
      final scale = isRecording
          ? (0.35 + level * 0.85 * (0.65 + 0.35 * math.sin(i * 1.1)))
          : 0.75;
      final barH = (size.height * baseFactor * scale).clamp(4.0, size.height);
      final alpha = (0.28 + baseFactor * 0.55).clamp(0.25, 0.85);
      final paint = Paint()
        ..color = (isRecording ? EchoColors.statusRecording : Colors.white)
            .withValues(alpha: alpha)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(x, midY - barH / 2),
        Offset(x, midY + barH / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LauncherTickWavePainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.isRecording != isRecording;
}

/// Interactive precision micro-tick scrubber bar inside the floating Obsidian
/// mini-player capsule (vivid red playhead + orange bookmark dots).
class IslandTickScrubber extends StatelessWidget {
  const IslandTickScrubber({
    super.key,
    required this.progress,
    required this.bookmarkFractions,
    required this.onSeekFraction,
  });

  final double progress; // 0.0..1.0
  final List<double> bookmarkFractions;
  final ValueChanged<double> onSeekFraction;

  void _handleTouch(Offset localPos, double width) {
    if (width <= 0) return;
    final frac = (localPos.dx / width).clamp(0.0, 1.0);
    onSeekFraction(frac);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _handleTouch(d.localPosition, width),
          onHorizontalDragUpdate: (d) => _handleTouch(d.localPosition, width),
          child: SizedBox(
            height: 36,
            width: width,
            child: CustomPaint(
              painter: _IslandTickScrubberPainter(
                progress: progress.clamp(0.0, 1.0),
                bookmarkFractions: bookmarkFractions,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _IslandTickScrubberPainter extends CustomPainter {
  const _IslandTickScrubberPainter({
    required this.progress,
    required this.bookmarkFractions,
  });

  final double progress;
  final List<double> bookmarkFractions;

  @override
  void paint(Canvas canvas, Size size) {
    final tickCount = (size.width / 6.5).floor().clamp(24, 56);
    final step = size.width / (tickCount - 1);
    final midY = size.height / 2 + 2;
    final playX = size.width * progress;

    for (var i = 0; i < tickCount; i++) {
      final x = i * step;
      final isMajor = i % 5 == 0;
      final isPlayed = x <= playX;
      final h = isMajor ? 16.0 : 9.0;
      final paint = Paint()
        ..color = isPlayed
            ? (isMajor ? Colors.white : const Color(0xFFB5B5BC))
            : (isMajor ? const Color(0xFF545458) : const Color(0xFF343438))
        ..strokeWidth = isMajor ? 1.8 : 1.3
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(x, midY - h / 2),
        Offset(x, midY + h / 2),
        paint,
      );
    }

    // Bookmark amber dots sitting cleanly above the tick bar
    final bmPaint = Paint()..color = EchoColors.statusBookmark;
    for (final frac in bookmarkFractions) {
      final bx = (frac.clamp(0.0, 1.0)) * size.width;
      canvas.drawCircle(Offset(bx, 5), 2.8, bmPaint);
    }

    // Vivid red playhead needle + center dot
    final headPaint = Paint()
      ..color = EchoColors.statusRecording
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(playX, midY - 12),
      Offset(playX, midY + 12),
      headPaint,
    );
    canvas.drawCircle(
      Offset(playX, midY),
      3.5,
      Paint()..color = EchoColors.statusRecording,
    );
  }

  @override
  bool shouldRepaint(_IslandTickScrubberPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.bookmarkFractions != bookmarkFractions;
}

/// Subtle breathing red recording indicator dot (static when Reduced Motion is on).
class BreathingRecordDot extends StatefulWidget {
  const BreathingRecordDot({
    super.key,
    required this.active,
    this.size = 12,
  });

  final bool active;
  final double size;

  @override
  State<BreathingRecordDot> createState() => _BreathingRecordDotState();
}

class _BreathingRecordDotState extends State<BreathingRecordDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(BreathingRecordDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.of(context).disableAnimations;
    if (!widget.active) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(
          color: EchoColors.islandTextMuted,
          shape: BoxShape.circle,
        ),
      );
    }
    if (reduced) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(
          color: EchoColors.statusRecording,
          shape: BoxShape.circle,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.45 + 0.55 * _controller.value;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: EchoColors.statusRecording.withValues(alpha: alpha),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: EchoColors.statusRecording.withValues(alpha: 0.35 * alpha),
                blurRadius: 8,
              ),
            ],
          ),
        );
      },
    );
  }
}
