import 'dart:math';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:flutter/foundation.dart';
import '../models/scan_settings.dart';
import '../models/crop_corners.dart';

class ImageProcessor {
  static const int _maxDim = 2000;

  static Uint8List? process(
      img.Image original, ScanSettings settings, int rotation) {
    try {
      img.Image image = _applyRotation(original, rotation);
      image = _scaleToMax(image);

      final threshold = settings.threshold;
      final contrast = settings.contrast;
      final brightness = settings.brightness;
      final shadow = settings.shadow;
      final sharpen = settings.sharpen;
      final saturation = settings.saturation;
      final colorMode = settings.colorMode;

      final hist = List.filled(256, 0);
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final p = image.getPixel(x, y);
          final lum = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
          hist[lum.clamp(0, 255)]++;
        }
      }

      int peak = 210, mx = 0;
      for (int i = 140; i < 250; i++) {
        if (hist[i] > mx) {
          mx = hist[i];
          peak = i;
        }
      }

      final whitePoint = (peak - (threshold - 20) * 1.25).round();
      final clampedWP = whitePoint.clamp(135, 248);
      final contrastFactor = 1 + (contrast / 100) * 5.5;
      final brightOff = brightness * 1.6;
      final shadowStr = shadow / 100;
      final sharpenStr = sharpen / 100;
      final satFactor = 1 + saturation / 100;

      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final p = image.getPixel(x, y);
          double r = p.r, g = p.g, b = p.b;
          final lum = 0.299 * r + 0.587 * g + 0.114 * b;

          if (colorMode) {
            final wf =
                ((lum - clampedWP) / (255 - clampedWP)).clamp(0.0, 1.0);
            r = _adjustPixel(r, brightOff, contrastFactor, wf, satFactor, lum);
            g = _adjustPixel(g, brightOff, contrastFactor, wf, satFactor, lum);
            b = _adjustPixel(b, brightOff, contrastFactor, wf, satFactor, lum);
          } else {
            double gray = lum + brightOff;
            gray = 128 + (gray - 128) * contrastFactor;
            if (gray > clampedWP) {
              gray = 255;
            } else if (gray > clampedWP - 28) {
              final t = (gray - (clampedWP - 28)) / 28;
              gray = (clampedWP - 28) + t * (255 - (clampedWP - 28));
              gray += (255 - gray) * t * 0.55;
            }
            if (gray < 70) gray *= 0.55;
            gray = gray.clamp(0, 255);
            r = g = b = gray.roundToDouble();
          }

          final newLum = 0.299 * r + 0.587 * g + 0.114 * b;
          final liftF = 1 - pow(newLum / 255, 2.2).toDouble();
          final boost = shadowStr * liftF * 100;
          final adjLum = (newLum + boost).clamp(0.0, 255.0);
          if (adjLum > newLum && newLum > 0) {
            final sf = adjLum / newLum;
            r = (r * sf).clamp(0, 255);
            g = (g * sf).clamp(0, 255);
            b = (b * sf).clamp(0, 255);
          }

          image.setPixelRgba(x, y, r.round(), g.round(), b.round(), 255);
        }
      }

      if (sharpenStr > 0.005) {
        image = _applySharpen(image, sharpenStr * 0.7);
      }

      final bytes = img.encodeJpg(image, quality: 93);
      return Uint8List.fromList(bytes);
    } catch (e) {
      debugPrint('Process error: $e');
      return null;
    }
  }

  static double _adjustPixel(double v, double brightOff,
      double contrastFactor, double wf, double satFactor, double lum) {
    double val = v + brightOff;
    val = 128 + (val - 128) * contrastFactor;
    val += (255 - val) * wf * 0.92;
    final gray = 0.299 * val + 0.587 * val + 0.114 * val;
    val = gray + (val - gray) * satFactor;
    return val.clamp(0, 255);
  }

  static img.Image _applySharpen(img.Image src, double strength) {
    final w = src.width, h = src.height;
    final copy = img.Image.from(src);
    const k = [0, -1, 0, -1, 9, -1, 0, -1, 0];

    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        double r = 0, g = 0, b = 0;
        for (int ky = -1; ky <= 1; ky++) {
          for (int kx = -1; kx <= 1; kx++) {
            final p = copy.getPixel(x + kx, y + ky);
            final kVal = k[(ky + 1) * 3 + (kx + 1)];
            r += p.r * kVal;
            g += p.g * kVal;
            b += p.b * kVal;
          }
        }
        final orig = src.getPixel(x, y);
        r = orig.r + (r - orig.r) * strength;
        g = orig.g + (g - orig.g) * strength;
        b = orig.b + (b - orig.b) * strength;
        src.setPixelRgba(
            x, y, r.round().clamp(0, 255), g.round().clamp(0, 255),
            b.round().clamp(0, 255), 255);
      }
    }
    return src;
  }

  static img.Image _applyRotation(img.Image src, int rotation) {
    final r = ((rotation % 360) + 360) % 360;
    if (r == 0) return src;
    if (r == 90) return img.copyRotate(src, 90);
    if (r == 180) return img.copyRotate(src, 180);
    if (r == 270) return img.copyRotate(src, 270);
    return src;
  }

  static img.Image _scaleToMax(img.Image src) {
    final maxDim = _maxDim;
    final m = max(src.width, src.height);
    if (m <= maxDim) return src;
    final scale = maxDim / m;
    final w = (src.width * scale).round();
    final h = (src.height * scale).round();
    return img.copyResize(src, width: w, height: h);
  }

  static Uint8List? processOriginal(img.Image original, int rotation) {
    try {
      img.Image image = _applyRotation(original, rotation);
      image = _scaleToMax(image);
      final bytes = img.encodeJpg(image, quality: 90);
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }

  static CropCorners? autoCrop(img.Image original) {
    try {
      final scale = min(1.0, 400 / max(original.width, original.height));
      final w = (original.width * scale).round();
      final h = (original.height * scale).round();
      final image = img.copyResize(original, width: w, height: h);

      final gray = List.generate(w * h, (i) {
        final p = image.getPixel(i % w, i ~/ w);
        return (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
      });

      final hist = List.filled(256, 0);
      for (final v in gray) hist[v.clamp(0, 255)]++;
      int total = gray.length;
      double sum = 0, sumB = 0;
      int wB = 0;
      double maxVar = 0;
      int thresh = 128;
      for (int i = 0; i < 256; i++) sum += i * hist[i];
      for (int t = 0; t < 256; t++) {
        wB += hist[t];
        if (wB == 0) continue;
        final wF = total - wB;
        if (wF == 0) break;
        sumB += t * hist[t];
        final meanB = sumB / wB;
        final meanF = (sum - sumB) / wF;
        final varB =
            wB.toDouble() * wF.toDouble() * (meanB - meanF) * (meanB - meanF);
        if (varB > maxVar) {
          maxVar = varB;
          thresh = t;
        }
      }

      final mask = gray.map((v) => v > thresh ? 1 : 0).toList();

      final dilated = List.filled(w * h, 0);
      for (int y = 1; y < h - 1; y++) {
        for (int x = 1; x < w - 1; x++) {
          int v = 0;
          for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
              v = max(v, mask[(y + dy) * w + (x + dx)]);
            }
          }
          dilated[y * w + x] = v;
        }
      }

      final closed = List.filled(w * h, 0);
      for (int y = 1; y < h - 1; y++) {
        for (int x = 1; x < w - 1; x++) {
          int v = 1;
          for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
              v = min(v, dilated[(y + dy) * w + (x + dx)]);
            }
          }
          closed[y * w + x] = v;
        }
      }

      int minX = w, minY = h, maxX = 0, maxY = 0;
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          if (closed[y * w + x] == 1) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }

      if (minX >= maxX || minY >= maxY) return null;

      final cc = CropCorners();
      cc.tlX = minX / w;
      cc.tlY = minY / h;
      cc.trX = maxX / w;
      cc.trY = minY / h;
      cc.blX = minX / w;
      cc.blY = maxY / h;
      cc.brX = maxX / w;
      cc.brY = maxY / h;
      return cc;
    } catch (_) {
      return null;
    }
  }

  static Uint8List? aiEnhance(img.Image original) {
    try {
      final scale = min(1.0, 1500 / max(original.width, original.height));
      final w = (original.width * scale).round();
      final h = (original.height * scale).round();
      final image = img.copyResize(original, width: w, height: h);

      final gray = List.filled(w * h, 0.0);
      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final p = image.getPixel(x, y);
          gray[y * w + x] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        }
      }

      final integral = List.filled(w * h, 0.0);
      final sqIntegral = List.filled(w * h, 0.0);
      for (int y = 0; y < h; y++) {
        double rowSum = 0, rowSqSum = 0;
        for (int x = 0; x < w; x++) {
          final idx = y * w + x;
          final v = gray[idx];
          rowSum += v;
          rowSqSum += v * v;
          if (y == 0) {
            integral[idx] = rowSum;
            sqIntegral[idx] = rowSqSum;
          } else {
            integral[idx] = integral[idx - w] + rowSum;
            sqIntegral[idx] = sqIntegral[idx - w] + rowSqSum;
          }
        }
      }

      double getIntegral(List<double> arr, int x1, int y1, int x2, int y2) {
        double val = arr[y2 * w + x2];
        if (x1 > 0) val -= arr[y2 * w + (x1 - 1)];
        if (y1 > 0) val -= arr[(y1 - 1) * w + x2];
        if (x1 > 0 && y1 > 0) val += arr[(y1 - 1) * w + (x1 - 1)];
        return val;
      }

      final windowSize = max(19, (min(w, h) * 0.04).floor());
      final half = windowSize ~/ 2;
      const k = 0.25;
      const R = 128.0;
      final binary = List.filled(w * h, 0);

      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final x1 = max(0, x - half),
              x2 = min(w - 1, x + half);
          final y1 = max(0, y - half),
              y2 = min(h - 1, y + half);
          final area = (x2 - x1 + 1) * (y2 - y1 + 1);
          final sum = getIntegral(integral, x1, y1, x2, y2);
          final sqSum = getIntegral(sqIntegral, x1, y1, x2, y2);
          final mean = sum / area;
          final variance = max(0.0, sqSum / area - mean * mean);
          final std = sqrt(variance);
          final thresh = mean * (1 + k * ((std / R) - 1));
          binary[y * w + x] = gray[y * w + x] > thresh ? 255 : 0;
        }
      }

      final cleaned = List.filled(w * h, 0);
      for (int y = 2; y < h - 2; y++) {
        for (int x = 2; x < w - 2; x++) {
          final idx = y * w + x;
          int whiteCount = 0;
          for (int dy = -1; dy <= 1; dy++) {
            for (int dx = -1; dx <= 1; dx++) {
              if (binary[(y + dy) * w + (x + dx)] == 255) whiteCount++;
            }
          }
          if (binary[idx] == 0 && whiteCount >= 7) cleaned[idx] = 255;
          else if (binary[idx] == 255 && whiteCount >= 3) cleaned[idx] = 255;
          else if (binary[idx] == 255 && whiteCount < 3) cleaned[idx] = 0;
          else cleaned[idx] = binary[idx];
        }
      }

      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          if (x < 2 || x >= w - 2 || y < 2 || y >= h - 2) {
            cleaned[y * w + x] = binary[y * w + x];
          }
        }
      }

      for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
          final v = cleaned[y * w + x];
          image.setPixelRgba(x, y, v, v, v, 255);
        }
      }

      final result = _applySharpen(image, 0.12);
      return Uint8List.fromList(img.encodeJpg(result, quality: 96));
    } catch (e) {
      debugPrint('AI Enhance error: $e');
      return null;
    }
  }

  static ScanSettings autoAnalyze(img.Image original) {
    final scale = min(1.0, 400 / max(original.width, original.height));
    final w = (original.width * scale).round();
    final h = (original.height * scale).round();
    final image = img.copyResize(original, width: w, height: h);

    final total = w * h;
    final hist = List.filled(256, 0);
    double sumL = 0;
    final lums = List.filled(total, 0.0);

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = image.getPixel(x, y);
        final L = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
        hist[L.clamp(0, 255)]++;
        sumL += L;
        lums[y * w + x] = L.toDouble();
      }
    }

    final meanL = sumL / total;
    int peak = 210, pkCnt = 0;
    for (int i = 145; i < 250; i++) {
      if (hist[i] > pkCnt) {
        pkCnt = hist[i];
        peak = i;
      }
    }

    double vari = 0;
    for (int i = 0; i < total; i++) {
      vari += (lums[i] - meanL) * (lums[i] - meanL);
    }
    final stdDev = sqrt(vari / total);

    int darkCnt = 0;
    for (int i = 0; i < 55; i++) darkCnt += hist[i];
    final darkPct = (darkCnt / total) * 100;

    final s = ScanSettings();
    s.threshold =
        (28 + (255 - peak) * 0.48).round().clamp(18, 92).toDouble();
    s.contrast =
        (33 - stdDev * 0.65).round().clamp(2, 62).toDouble();
    s.brightness =
        ((128 - meanL) * 0.38).round().clamp(-22, 42).toDouble();
    s.shadow =
        (darkPct * 1.4 + max(0.0, (128 - meanL)) * 0.25)
            .round()
            .clamp(3, 90)
            .toDouble();
    s.sharpen =
        (25 + stdDev * 0.5).round().clamp(10, 70).toDouble();
    return s;
  }

  static Uint8List? applyCrop(
      img.Image original, CropCorners corners, int rotation) {
    try {
      img.Image image = _applyRotation(original, rotation);
      final cw = image.width, ch = image.height;
      final pts = [
        (corners.tlX * cw).round(),
        (corners.tlY * ch).round(),
        (corners.trX * cw).round(),
        (corners.trY * ch).round(),
        (corners.brX * cw).round(),
        (corners.brY * ch).round(),
        (corners.blX * cw).round(),
        (corners.blY * ch).round(),
      ];
      final minX = [pts[0], pts[2], pts[4], pts[6]].reduce(min);
      final minY = [pts[1], pts[3], pts[5], pts[7]].reduce(min);
      final maxX = [pts[0], pts[2], pts[4], pts[6]].reduce(max);
      final maxY = [pts[1], pts[3], pts[5], pts[7]].reduce(max);
      if (maxX - minX < 20 || maxY - minY < 20) return null;
      final cropped = img.copyCrop(
          image, x: minX, y: minY, width: maxX - minX, height: maxY - minY);
      return Uint8List.fromList(img.encodeJpg(cropped, quality: 95));
    } catch (_) {
      return null;
    }
  }
}
