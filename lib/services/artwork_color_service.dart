import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/media_models.dart';

class ArtworkColorService {
  ArtworkColorService._();
  static final instance = ArtworkColorService._();

  final Map<String, Color> _cache = {};

  Color? cached(String url) => _cache[resolveLowArtworkUrl(url)];

  Future<Color> getDominantColor(
    String url, {
    Color fallback = const Color(0xff2d4046),
  }) async {
    if (url.isEmpty) return fallback;
    final lowUrl = resolveLowArtworkUrl(url);
    final hit = _cache[lowUrl];
    if (hit != null) return hit;

    try {
      final provider = ResizeImage(NetworkImage(lowUrl), width: 32, height: 32);
      final image = await _loadImage(provider)
          .timeout(const Duration(seconds: 4));
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (bytes == null) return fallback;

      final color =
          _extractDominantColor(bytes.buffer.asUint8List()) ?? fallback;
      _cache[lowUrl] = color;
      return color;
    } catch (_) {
      return fallback;
    }
  }

  Future<ui.Image> _loadImage(ImageProvider provider) {
    final completer = Completer<ui.Image>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) {
          completer.complete(info.image);
        }
        stream.removeListener(listener);
      },
      onError: (error, stackTrace) {
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }

  Color? _extractDominantColor(List<int> rgba) {
    final bucketCounts = <int, int>{};
    final bucketR = <int, int>{};
    final bucketG = <int, int>{};
    final bucketB = <int, int>{};

    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 128) continue;
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];

      final maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
      final minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
      // Skip near-black and near-white pixels when better colors exist.
      if (maxC < 26 || minC > 232) continue;

      final key = ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3);
      bucketCounts[key] = (bucketCounts[key] ?? 0) + 1;
      bucketR[key] = (bucketR[key] ?? 0) + r;
      bucketG[key] = (bucketG[key] ?? 0) + g;
      bucketB[key] = (bucketB[key] ?? 0) + b;
    }

    if (bucketCounts.isEmpty) return null;

    int? bestKey;
    var bestScore = -1.0;

    for (final entry in bucketCounts.entries) {
      final count = entry.value;
      final r = bucketR[entry.key]! / count;
      final g = bucketG[entry.key]! / count;
      final b = bucketB[entry.key]! / count;
      final hsv = HSVColor.fromColor(
        Color.fromARGB(255, r.round(), g.round(), b.round()),
      );
      final score = count * (0.35 + hsv.saturation * 1.5);
      if (score > bestScore) {
        bestScore = score;
        bestKey = entry.key;
      }
    }

    if (bestKey == null) return null;
    final count = bucketCounts[bestKey]!;
    final raw = Color.fromARGB(
      255,
      (bucketR[bestKey]! / count).round(),
      (bucketG[bestKey]! / count).round(),
      (bucketB[bestKey]! / count).round(),
    );

    final hsl = HSLColor.fromColor(raw);
    return hsl
        .withLightness(hsl.lightness.clamp(0.20, 0.34))
        .withSaturation(hsl.saturation.clamp(0.18, 0.72))
        .toColor();
  }
}
