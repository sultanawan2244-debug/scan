import 'dart:typed_data';
import 'scan_settings.dart';
import 'crop_corners.dart';

class HistorySnapshot {
  final ScanSettings settings;
  final bool colorMode;
  final int rotation;
  final CropCorners? cropCorners;
  final Uint8List? processedBytes;

  HistorySnapshot({
    required this.settings,
    required this.colorMode,
    required this.rotation,
    this.cropCorners,
    this.processedBytes,
  });
}
