import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../common/widgets/logged_network_image.dart';

@immutable
class ArtworkPalette {
  const ArtworkPalette({
    required this.primary,
    required this.secondary,
    required this.ambient,
  });

  final Color primary;
  final Color secondary;
  final Color ambient;
}

/// Extracts a balanced multi-tone ambient palette from album artwork.
///
/// Instead of picking a single dominant bucket (which fails on split-color or
/// high-contrast covers), it blends the overall chromatic distribution for the
/// ambient glow and picks two well-separated tones for layered lighting.
class ArtworkPaletteService {
  ArtworkPaletteService._();

  static final instance = ArtworkPaletteService._();

  final _cache = LinkedHashMap<String, ArtworkPalette>();
  final _pending = <String, Future<ArtworkPalette?>>{};

  ArtworkPalette? cached(String? url) {
    final key = url?.trim() ?? '';
    if (key.isEmpty) return null;
    return _cache[key];
  }

  Future<ArtworkPalette?> extract(String? url) {
    final key = url?.trim() ?? '';
    if (key.isEmpty) return Future.value(null);
    final hit = _cache[key];
    if (hit != null) return Future.value(hit);
    return _pending[key] ??= _loadAndExtract(key).whenComplete(() {
      _pending.remove(key);
    });
  }

  Future<ArtworkPalette?> _loadAndExtract(String url) async {
    try {
      final image = await _resolveUiImage(LoggedNetworkImage(url));
      if (image == null) return null;
      try {
        final palette = await _computePalette(image);
        if (palette != null) {
          if (_cache.length >= 48) {
            _cache.remove(_cache.keys.first);
          }
          _cache[url] = palette;
        }
        return palette;
      } finally {
        image.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  Future<ui.Image?> _resolveUiImage(ImageProvider provider) {
    final completer = Completer<ui.Image?>();
    final stream = provider.resolve(const ImageConfiguration(size: Size(64, 64)));
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) {
          completer.complete(info.image.clone());
        }
        info.dispose();
      },
      onError: (_, _) {
        stream.removeListener(listener);
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      },
    );
    stream.addListener(listener);
    return completer.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () {
        stream.removeListener(listener);
        return null;
      },
    );
  }

  Future<ArtworkPalette?> _computePalette(ui.Image source) async {
    const sampleSize = 24;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..filterQuality = FilterQuality.low;
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      Rect.fromLTWH(0, 0, sampleSize.toDouble(), sampleSize.toDouble()),
      paint,
    );
    final picture = recorder.endRecording();
    final sampled = await picture.toImage(sampleSize, sampleSize);
    picture.dispose();

    try {
      final bytes = await sampled.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) return null;
      final data = bytes.buffer.asUint8List();

      double sumR = 0, sumG = 0, sumB = 0, sumWeight = 0;
      double allR = 0, allG = 0, allB = 0, allWeight = 0;

      // 12 hue buckets (30 degrees each) to capture split/multi-tone covers.
      final bucketWeight = List<double>.filled(12, 0);
      final bucketR = List<double>.filled(12, 0);
      final bucketG = List<double>.filled(12, 0);
      final bucketB = List<double>.filled(12, 0);

      for (var i = 0; i + 3 < data.length; i += 4) {
        final a = data[i + 3];
        if (a < 128) continue;
        final r = data[i] / 255.0;
        final g = data[i + 1] / 255.0;
        final b = data[i + 2] / 255.0;
        final hsl = HSLColor.fromColor(Color.fromARGB(255, data[i], data[i + 1], data[i + 2]));

        allR += r;
        allG += g;
        allB += b;
        allWeight += 1;

        // Skip near-black / near-white text or borders when building chromatic blend.
        if (hsl.lightness < 0.08 || hsl.lightness > 0.92) continue;

        final chromaticWeight = 0.25 + hsl.saturation * 1.6;
        sumR += r * chromaticWeight;
        sumG += g * chromaticWeight;
        sumB += b * chromaticWeight;
        sumWeight += chromaticWeight;

        if (hsl.saturation >= 0.14) {
          final bucket = ((hsl.hue % 360) / 30).floor().clamp(0, 11);
          bucketWeight[bucket] += chromaticWeight;
          bucketR[bucket] += r * chromaticWeight;
          bucketG[bucket] += g * chromaticWeight;
          bucketB[bucket] += b * chromaticWeight;
        }
      }

      if (allWeight == 0) return null;

      final blendedRaw = sumWeight > 0
          ? Color.from(
              alpha: 1,
              red: (sumR / sumWeight).clamp(0.0, 1.0),
              green: (sumG / sumWeight).clamp(0.0, 1.0),
              blue: (sumB / sumWeight).clamp(0.0, 1.0),
            )
          : Color.from(
              alpha: 1,
              red: (allR / allWeight).clamp(0.0, 1.0),
              green: (allG / allWeight).clamp(0.0, 1.0),
              blue: (allB / allWeight).clamp(0.0, 1.0),
            );

      final ranked = <int>[
        for (var i = 0; i < 12; i++)
          if (bucketWeight[i] > 0) i,
      ]..sort((a, b) => bucketWeight[b].compareTo(bucketWeight[a]));

      Color primaryRaw = blendedRaw;
      Color secondaryRaw = blendedRaw;

      if (ranked.isNotEmpty) {
        final top = ranked.first;
        final topColor = Color.from(
          alpha: 1,
          red: (bucketR[top] / bucketWeight[top]).clamp(0.0, 1.0),
          green: (bucketG[top] / bucketWeight[top]).clamp(0.0, 1.0),
          blue: (bucketB[top] / bucketWeight[top]).clamp(0.0, 1.0),
        );
        // Blend 55% overall cover tone + 45% strongest chromatic tone so split covers harmonise.
        primaryRaw = Color.lerp(blendedRaw, topColor, 0.48)!;

        // Pick a second distinct tone (at least 2 hue buckets apart) for dual-glow depth.
        for (final candidate in ranked.skip(1)) {
          final diff = (candidate - top).abs();
          final circularDiff = diff > 6 ? 12 - diff : diff;
          if (circularDiff >= 2) {
            secondaryRaw = Color.from(
              alpha: 1,
              red: (bucketR[candidate] / bucketWeight[candidate]).clamp(0.0, 1.0),
              green: (bucketG[candidate] / bucketWeight[candidate]).clamp(0.0, 1.0),
              blue: (bucketB[candidate] / bucketWeight[candidate]).clamp(0.0, 1.0),
            );
            break;
          }
        }
        if (secondaryRaw == blendedRaw) {
          secondaryRaw = _shiftHue(primaryRaw, 28);
        }
      } else {
        secondaryRaw = _shiftHue(blendedRaw, 24);
      }

      return ArtworkPalette(
        primary: _refineTone(primaryRaw, minSat: 0.24, maxSat: 0.62, minLight: 0.36, maxLight: 0.54),
        secondary: _refineTone(secondaryRaw, minSat: 0.22, maxSat: 0.58, minLight: 0.38, maxLight: 0.58),
        ambient: _refineTone(blendedRaw, minSat: 0.20, maxSat: 0.54, minLight: 0.36, maxLight: 0.54),
      );
    } finally {
      sampled.dispose();
    }
  }

  static Color _refineTone(
    Color color, {
    required double minSat,
    required double maxSat,
    required double minLight,
    required double maxLight,
  }) {
    final hsl = HSLColor.fromColor(color);
    final saturation = hsl.saturation < 0.08
        ? hsl.saturation
        : hsl.saturation.clamp(minSat, maxSat);
    final lightness = hsl.lightness.clamp(minLight, maxLight);
    return hsl.withSaturation(saturation).withLightness(lightness).toColor();
  }

  static Color _shiftHue(Color color, double degrees) {
    final hsl = HSLColor.fromColor(color);
    return hsl.withHue((hsl.hue + degrees) % 360).toColor();
  }
}
