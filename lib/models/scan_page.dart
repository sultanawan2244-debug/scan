import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'scan_settings.dart';

class ScanPage {
  img.Image? originalImage;
  Uint8List originalBytes = Uint8List(0);
  Uint8List? processedBytes;
  int rotation = 0;
  ScanSettings settings = ScanSettings();
  String fileName = '';

  ScanPage(this.originalImage, this.originalBytes, this.fileName);
}
