class ScanSettings {
  double threshold = 60;
  double contrast = 28;
  double brightness = 8;
  double shadow = 20;
  double sharpen = 35;
  double saturation = 10;
  bool colorMode = true;

  ScanSettings();

  ScanSettings copy() {
    final s = ScanSettings();
    s.threshold = threshold;
    s.contrast = contrast;
    s.brightness = brightness;
    s.shadow = shadow;
    s.sharpen = sharpen;
    s.saturation = saturation;
    s.colorMode = colorMode;
    return s;
  }
}
