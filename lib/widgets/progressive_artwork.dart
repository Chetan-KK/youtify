import 'package:flutter/material.dart';

import '../models/media_models.dart';

/// Displays [lowUrl] immediately while loading [hdUrl] (with YouTube resolution
/// fallbacks) in the background, fading the HD image in once ready.
class ProgressiveArtwork extends StatefulWidget {
  const ProgressiveArtwork({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIconSize = 36,
    this.fallbackColor = const Color(0xff333333),
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double fallbackIconSize;
  final Color fallbackColor;

  @override
  State<ProgressiveArtwork> createState() => _ProgressiveArtworkState();
}

class _ProgressiveArtworkState extends State<ProgressiveArtwork> {
  late List<String> _hdCandidates;
  int _hdIndex = 0;

  @override
  void initState() {
    super.initState();
    _initCandidates();
  }

  @override
  void didUpdateWidget(covariant ProgressiveArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _initCandidates();
    }
  }

  void _initCandidates() {
    final low = resolveLowArtworkUrl(widget.url);
    final hd = resolveHdArtworkUrl(widget.url);
    final candidates = <String>[];
    void addCandidate(String u) {
      if (u.isNotEmpty && u != low && !candidates.contains(u)) {
        candidates.add(u);
      }
    }

    addCandidate(hd);
    if (hd.contains('/maxresdefault.jpg')) {
      addCandidate(hd.replaceFirst('/maxresdefault.jpg', '/sddefault.jpg'));
      addCandidate(hd.replaceFirst('/maxresdefault.jpg', '/hqdefault.jpg'));
    } else if (hd.contains('/sddefault.jpg')) {
      addCandidate(hd.replaceFirst('/sddefault.jpg', '/hqdefault.jpg'));
    }
    _hdCandidates = candidates;
    _hdIndex = 0;
  }

  @override
  Widget build(BuildContext context) {
    final lowUrl = resolveLowArtworkUrl(widget.url);
    final hdUrl = _hdIndex < _hdCandidates.length
        ? _hdCandidates[_hdIndex]
        : null;

    final lowImage = Image.network(
      lowUrl,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            const Positioned.fill(child: _ArtworkSkeleton()),
            AnimatedOpacity(
              opacity: frame != null ? 1 : 0,
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (_, _, _) => Container(
        width: widget.width,
        height: widget.height,
        color: widget.fallbackColor,
        alignment: Alignment.center,
        child: Icon(
          Icons.music_note,
          color: const Color(0xffb3b3b3),
          size: widget.fallbackIconSize,
        ),
      ),
    );

    final content = hdUrl == null
        ? lowImage
        : Stack(
            fit: StackFit.passthrough,
            children: [
              lowImage,
              Positioned.fill(
                child: Image.network(
                  hdUrl,
                  key: ValueKey(hdUrl),
                  width: widget.width,
                  height: widget.height,
                  fit: widget.fit,
                  frameBuilder:
                      (context, child, frame, wasSynchronouslyLoaded) {
                        if (wasSynchronouslyLoaded) return child;
                        return AnimatedOpacity(
                          opacity: frame != null ? 1 : 0,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          child: child,
                        );
                      },
                  errorBuilder: (_, _, _) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _hdIndex < _hdCandidates.length) {
                        setState(() => _hdIndex++);
                      }
                    });
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          );

    return Container(
      width: widget.width,
      height: widget.height,
      color: const Color(0xff282828),
      child: content,
    );
  }
}

class _ArtworkSkeleton extends StatefulWidget {
  const _ArtworkSkeleton();

  @override
  State<_ArtworkSkeleton> createState() => _ArtworkSkeletonState();
}

class _ArtworkSkeletonState extends State<_ArtworkSkeleton>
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
      color: Color.lerp(
        const Color(0xff242424),
        const Color(0xff383838),
        _controller.value,
      ),
    ),
  );
}
