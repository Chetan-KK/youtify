import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/player_service.dart';

const spotifyGreen = Color(0xff1ed760);
const spotifyBlack = Color(0xff121212);
const spotifySurface = Color(0xff242424);
const spotifyFieldBg = Color(0xff3e3e3e);
const spotifyMuted = Color(0xffb3b3b3);

class SpotifyPrimaryButton extends StatelessWidget {
  const SpotifyPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: spotifyGreen,
        disabledBackgroundColor: spotifyGreen.withValues(alpha: 0.45),
        foregroundColor: spotifyBlack,
        shape: const StadiumBorder(),
      ),
      child: loading
          ? const SpotifyButtonLoader(size: 20, strokeWidth: 2.4)
          : Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
    ),
  );
}

class SpotifyOutlinedButton extends StatelessWidget {
  const SpotifyOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 50,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Color(0xff555555)),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 20),
            const SizedBox(width: 10),
          ],
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ],
      ),
    ),
  );
}

class SpotifyTextField extends StatefulWidget {
  const SpotifyTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.helper,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction,
    this.autofocus = false,
    this.autofillHints,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? helper;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool autofocus;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;

  @override
  State<SpotifyTextField> createState() => _SpotifyTextFieldState();
}

class _SpotifyTextFieldState extends State<SpotifyTextField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        widget.label,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: -.3,
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: widget.controller,
        obscureText: _hidden,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        autofocus: widget.autofocus,
        autofillHints: widget.autofillHints,
        onSubmitted: widget.onSubmitted,
        style: const TextStyle(color: Colors.white, fontSize: 16),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: const TextStyle(color: Color(0xff8e8e8e)),
          filled: true,
          fillColor: spotifyFieldBg,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(5),
            borderSide: const BorderSide(color: Colors.white, width: 1.2),
          ),
          suffixIcon: widget.obscure
              ? IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(
                    _hidden ? Icons.visibility_off : Icons.visibility,
                    color: spotifyMuted,
                  ),
                )
              : null,
        ),
      ),
      if (widget.helper != null) ...[
        const SizedBox(height: 8),
        Text(
          widget.helper!,
          style: const TextStyle(color: spotifyMuted, fontSize: 12),
        ),
      ],
    ],
  );
}

class SpotifyOtpInput extends StatefulWidget {
  const SpotifyOtpInput({super.key, required this.onChanged, this.onCompleted});

  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<SpotifyOtpInput> createState() => _SpotifyOtpInputState();
}

class _SpotifyOtpInputState extends State<SpotifyOtpInput> {
  final _controllers = List.generate(6, (_) => TextEditingController());
  final _nodes = List.generate(6, (_) => FocusNode());

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _code => _controllers.map((c) => c.text).join();

  void _handleInput(int index, String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 1) {
      for (var i = 0; i < 6; i++) {
        _controllers[i].text = i < digits.length ? digits[i] : '';
      }
      final nextIndex = digits.length.clamp(0, 5);
      _nodes[nextIndex].requestFocus();
    } else if (digits.isNotEmpty) {
      _controllers[index].text = digits;
      if (index < 5) {
        _nodes[index + 1].requestFocus();
      } else {
        _nodes[index].unfocus();
      }
    } else if (index > 0) {
      _nodes[index - 1].requestFocus();
    }

    final code = _code;
    widget.onChanged(code);
    if (code.length == 6) {
      widget.onCompleted?.call(code);
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: List.generate(
      6,
      (i) => SizedBox(
        width: 46,
        height: 56,
        child: TextField(
          controller: _controllers[i],
          focusNode: _nodes[i],
          autofocus: i == 0,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: spotifyFieldBg,
            contentPadding: EdgeInsets.zero,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: spotifyGreen, width: 1.5),
            ),
          ),
          onChanged: (value) => _handleInput(i, value),
        ),
      ),
    ),
  );
}

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 4,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Color.lerp(
          const Color(0xff222222),
          const Color(0xff333333),
          _controller.value,
        ),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    ),
  );
}

class PulseEffect extends StatefulWidget {
  const PulseEffect({
    super.key,
    required this.active,
    required this.child,
    this.minOpacity = 0.55,
  });

  final bool active;
  final Widget child;
  final double minOpacity;

  @override
  State<PulseEffect> createState() => _PulseEffectState();
}

class _PulseEffectState extends State<PulseEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PulseEffect oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final opacity = 1.0 - (_controller.value * (1.0 - widget.minOpacity));
        return Opacity(opacity: opacity, child: child);
      },
      child: widget.child,
    );
  }
}

/// Animated 3-bar Spotify-style equalizer icon for the currently playing track.
class PlayingBarsIcon extends StatefulWidget {
  const PlayingBarsIcon({
    super.key,
    this.playing = true,
    this.color = spotifyGreen,
    this.size = 18,
  });

  final bool playing;
  final Color color;
  final double size;

  @override
  State<PlayingBarsIcon> createState() => _PlayingBarsIconState();
}

class _PlayingBarsIconState extends State<PlayingBarsIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PlayingBarsIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.playing && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barWidth = (widget.size * 0.18).clamp(2.0, 4.0);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value * 2 * math.pi;
          final factors = widget.playing
              ? [
                  0.32 + 0.68 * (0.5 + 0.5 * math.sin(t)),
                  0.32 + 0.68 * (0.5 + 0.5 * math.sin(t + 2.1)),
                  0.32 + 0.68 * (0.5 + 0.5 * math.sin(t + 4.2)),
                ]
              : const [0.35, 0.55, 0.28];
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final f in factors)
                Container(
                  width: barWidth,
                  height: widget.size * f,
                  decoration: BoxDecoration(
                    color: widget.color,
                    borderRadius: BorderRadius.circular(barWidth / 2),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class SpotifyLoader extends StatelessWidget {
  const SpotifyLoader({
    super.key,
    this.size = 24,
    this.strokeWidth = 2.4,
    this.color = spotifyGreen,
  });

  final double size;
  final double strokeWidth;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CircularProgressIndicator(strokeWidth: strokeWidth, color: color),
  );
}

class SpotifyButtonLoader extends StatelessWidget {
  const SpotifyButtonLoader({
    super.key,
    this.size = 16,
    this.strokeWidth = 2.2,
  });

  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) => SpotifyLoader(
    size: size,
    strokeWidth: strokeWidth,
    color: spotifyBlack,
  );
}

Future<bool> showAppConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    backgroundColor: const Color(0xff282828),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(color: spotifyMuted, fontSize: 13.5),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(
                backgroundColor: destructive ? Colors.redAccent : spotifyGreen,
                foregroundColor: destructive ? Colors.white : spotifyBlack,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                confirmLabel,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                cancelLabel,
                style: const TextStyle(
                  color: spotifyMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return result == true;
}

Future<String?> showAppTextInputSheet(
  BuildContext context, {
  required String title,
  required String initialValue,
  required String hintText,
  String confirmLabel = 'Save',
  String cancelLabel = 'Cancel',
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: const Color(0xff282828),
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _AppTextInputSheet(
      title: title,
      initialValue: initialValue,
      hintText: hintText,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
}

class _AppTextInputSheet extends StatefulWidget {
  const _AppTextInputSheet({
    required this.title,
    required this.initialValue,
    required this.hintText,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String initialValue;
  final String hintText;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_AppTextInputSheet> createState() => _AppTextInputSheetState();
}

class _AppTextInputSheetState extends State<_AppTextInputSheet> {
  late final _controller = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text.trim());

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 4, 22, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: const TextStyle(color: spotifyMuted),
                filled: true,
                fillColor: spotifyFieldBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: spotifyGreen,
                foregroundColor: spotifyBlack,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                widget.confirmLabel,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                widget.cancelLabel,
                style: const TextStyle(
                  color: spotifyMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SmartShuffleIcon extends StatelessWidget {
  const SmartShuffleIcon({
    super.key,
    required this.mode,
    this.size = 24,
  });

  final ShuffleMode mode;
  final double size;

  @override
  Widget build(BuildContext context) {
    final active = mode != ShuffleMode.off;
    final color = active ? spotifyGreen : Colors.white;
    if (mode != ShuffleMode.smart) {
      return Icon(Icons.shuffle, color: color, size: size);
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(Icons.shuffle, color: color, size: size),
        Positioned(
          right: -4,
          top: -4,
          child: Icon(
            Icons.auto_awesome,
            color: spotifyGreen,
            size: size * 0.48,
          ),
        ),
      ],
    );
  }
}
