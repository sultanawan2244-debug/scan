import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:came_scanner/services/image_processor.dart';
import 'package:came_scanner/models/scan_settings.dart';

void main() {
  group('ImageProcessor', () {
    late img.Image testImage;

    setUp(() {
      testImage = img.Image(width: 100, height: 100);
      for (int y = 0; y < 100; y++) {
        for (int x = 0; x < 100; x++) {
          testImage.setPixelRgba(x, y, 200, 200, 200, 255);
        }
      }
    });

    test('process returns processed bytes', () {
      final settings = ScanSettings();
      final result = ImageProcessor.process(testImage, settings, 0);
      expect(result, isNotNull);
      expect(result!.isNotEmpty, true);
    });

    test('process handles rotation', () {
      final settings = ScanSettings();
      final result0 = ImageProcessor.process(testImage, settings, 0);
      final result90 = ImageProcessor.process(testImage, settings, 90);
      expect(result0, isNotNull);
      expect(result90, isNotNull);
    });

    test('processOriginal returns bytes', () {
      final result = ImageProcessor.processOriginal(testImage, 0);
      expect(result, isNotNull);
      expect(result!.isNotEmpty, true);
    });

    test('autoAnalyze returns ScanSettings', () {
      final result = ImageProcessor.autoAnalyze(testImage);
      expect(result, isA<ScanSettings>());
      expect(result.threshold, greaterThan(0));
    });

    test('autoCrop returns null on uniform image', () {
      final result = ImageProcessor.autoCrop(testImage);
      expect(result, isNull);
    });
  });
}
