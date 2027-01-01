import 'package:flutter/material.dart';

import '../models/media_models.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';
import '../services/room_service.dart';
import 'spotify_ui.dart';

class SyncedLyricsList extends StatefulWidget {
  const SyncedLyricsList({
    super.key,
    required this.video,
    required this.position,
    required this.canSeek,
    required this.onSeek,
    this.compact = false,
    this.autoScroll = true,
    this.fontSize = 20,
  });

  final Video video;
  final Duration position;
  final bool canSeek;
  final ValueChanged<Duration> onSeek;
  final bool compact;
  final bool autoScroll;
  final double fontSize;

  @override
  State<SyncedLyricsList> createState() => _SyncedLyricsListState();
}

class _SyncedLyricsListState extends State<SyncedLyricsList> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};
  LyricsData? _data;
  bool _loading = true;
  int _lastActiveIndex = -1;
  bool _userScrolling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.id != widget.video.id) {
      _lastActiveIndex = -1;
      _lineKeys.clear();
      _load();
    } else if (widget.autoScroll && _data != null && _data!.isSynced) {
      final idx = LyricsService.activeIndex(_data!.lines, widget.position);
      if (idx != _lastActiveIndex && idx >= 0) {
        _lastActiveIndex = idx;
        _scrollToActive(idx);
      }
    }
  }

  Future<void> _load() async {
    final cached = LyricsService.instance.cached(widget.video.id);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _data = cached;
          _loading = false;
        });
        _scrollInitialIfNeeded();
      }
      return;
    }
    setState(() {
      _loading = true;
      _data = null;
    });
    final fetched = await LyricsService.instance.getLyrics(
      widget.video,
      durationSeconds: PlayerService.instance.duration.inSeconds,
    );
    if (!mounted) return;
    setState(() {
      _data = fetched;
      _loading = false;
    });
    _scrollInitialIfNeeded();
  }

  void _scrollInitialIfNeeded() {
    if (!widget.autoScroll || _data == null || !_data!.isSynced) return;
    final idx = LyricsService.activeIndex(_data!.lines, widget.position);
    if (idx >= 0) {
      _lastActiveIndex = idx;
      _scrollToActive(idx, instant: true);
    }
  }

  void _scrollToActive(int idx, {bool instant = false}) {
    if (_userScrolling && !instant) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _lineKeys[idx]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: Duration(milliseconds: instant ? 220 : 380),
          curve: Curves.easeOutCubic,
          alignment: widget.compact ? 0.25 : 0.35,
        );
      } else if (_scrollController.hasClients) {
        final est = (idx * 52.0 - 160).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.jumpTo(est);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final nextCtx = _lineKeys[idx]?.currentContext;
          if (nextCtx != null) {
            Scrollable.ensureVisible(
              nextCtx,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: widget.compact ? 0.25 : 0.35,
            );
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: SpotifyLoader(size: 24),
        ),
      );
    }
    final data = _data;
    if (data == null || data.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Lyrics not available for this song.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    final activeIdx = data.isSynced
        ? LyricsService.activeIndex(data.lines, widget.position)
        : -1;

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is ScrollStartNotification && n.dragDetails != null) {
          _userScrolling = true;
        } else if (n is ScrollEndNotification) {
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) _userScrolling = false;
          });
        }
        return false;
      },
      child: ListView.builder(
        controller: _scrollController,
        padding: EdgeInsets.symmetric(
          horizontal: widget.compact ? 16 : 22,
          vertical: widget.compact ? 8 : 24,
        ),
        itemCount: data.lines.length,
        itemBuilder: (context, i) {
          final line = data.lines[i];
          final isCurrent = i == activeIdx;
          final isPast = activeIdx >= 0 && i < activeIdx;
          final key = _lineKeys.putIfAbsent(i, () => GlobalKey());

          return Padding(
            key: key,
            padding: EdgeInsets.symmetric(vertical: widget.compact ? 7 : 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: data.isSynced
                  ? () {
                      if (!widget.canSeek) {
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Only the room host can seek in a room.',
                              ),
                            ),
                          );
                        return;
                      }
                      _userScrolling = false;
                      widget.onSeek(line.time);
                    }
                  : null,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                style: TextStyle(
                  fontSize: isCurrent ? widget.fontSize + 2 : widget.fontSize,
                  fontWeight: FontWeight.w800,
                  height: 1.32,
                  color: !data.isSynced
                      ? Colors.white
                      : isCurrent
                      ? Colors.white
                      : isPast
                      ? Colors.white.withValues(alpha: 0.48)
                      : Colors.white.withValues(alpha: 0.78),
                ),
                child: Text(line.text),
              ),
            ),
          );
        },
      ),
    );
  }
}

class FullScreenLyricsScreen extends StatefulWidget {
  const FullScreenLyricsScreen({super.key, required this.bgColor});

  final Color bgColor;

  @override
  State<FullScreenLyricsScreen> createState() => _FullScreenLyricsScreenState();
}

class _FullScreenLyricsScreenState extends State<FullScreenLyricsScreen> {
  double? _dragMs;

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        PlayerService.instance,
        RoomService.instance,
      ]),
      builder: (context, _) {
        final player = PlayerService.instance;
        final video = player.currentVideo;
        if (video == null) {
          return const Scaffold(backgroundColor: spotifyBlack);
        }
        final isRoomListener =
            RoomService.instance.inRoom && !RoomService.instance.isOwner;
        final durationMs = player.duration.inMilliseconds.toDouble();
        final sliderMax = durationMs > 0 ? durationMs : 1.0;
        final rawValue = _dragMs ?? player.position.inMilliseconds.toDouble();
        final sliderValue = rawValue.clamp(0.0, sliderMax);
        final displayPos = Duration(milliseconds: sliderValue.round());

        return Scaffold(
          backgroundColor: widget.bgColor,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 30,
                          color: Colors.white,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              video.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              video.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                Expanded(
                  child: SyncedLyricsList(
                    video: video,
                    position: player.position,
                    canSeek: !isRoomListener,
                    onSeek: player.seekTo,
                    fontSize: 23,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 20),
                  child: Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          padding: EdgeInsets.zero,
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.white,
                        ),
                        child: Slider(
                          value: durationMs > 0 ? sliderValue : 0,
                          max: sliderMax,
                          onChangeStart: (durationMs > 0 && !isRoomListener)
                              ? (v) => setState(() => _dragMs = v)
                              : null,
                          onChanged: (durationMs > 0 && !isRoomListener)
                              ? (v) => setState(() => _dragMs = v)
                              : null,
                          onChangeEnd: (durationMs > 0 && !isRoomListener)
                              ? (v) {
                                  setState(() => _dragMs = null);
                                  player.seekTo(
                                    Duration(milliseconds: v.round()),
                                  );
                                }
                              : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(displayPos),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            _formatDuration(player.duration),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () {
                          if (RoomService.instance.inRoom &&
                              RoomService.instance.isOwner) {
                            RoomService.instance.ownerTogglePlayPause();
                          } else {
                            player.togglePlayPause();
                          }
                        },
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 62,
                          height: 62,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: player.isLoading
                              ? const SpotifyButtonLoader(
                                  size: 24,
                                  strokeWidth: 2.8,
                                )
                              : Icon(
                                  player.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  color: spotifyBlack,
                                  size: 36,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
