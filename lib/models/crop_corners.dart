class CropCorners {
  double tlX, tlY, trX, trY, blX, blY, brX, brY;

  CropCorners()
      : tlX = 0.05,
        tlY = 0.05,
        trX = 0.95,
        trY = 0.05,
        blX = 0.05,
        blY = 0.95,
        brX = 0.95,
        brY = 0.95;

  CropCorners copy() {
    final c = CropCorners();
    c.tlX = tlX;
    c.tlY = tlY;
    c.trX = trX;
    c.trY = trY;
    c.blX = blX;
    c.blY = blY;
    c.brX = brX;
    c.brY = brY;
    return c;
  }
}
