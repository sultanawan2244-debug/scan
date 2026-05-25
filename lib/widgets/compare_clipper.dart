import 'package:flutter/material.dart';

class CompareClipper extends CustomClipper<Rect> {
  final double position;
  final bool rightSide;

  const CompareClipper(this.position, this.rightSide);

  @override
  Rect getClip(Size size) {
    if (rightSide) {
      return Rect.fromLTRB(size.width * position, 0, size.width, size.height);
    }
    return Rect.fromLTRB(0, 0, size.width * position, size.height);
  }

  @override
  bool shouldReclip(CompareClipper old) =>
      old.position != position || old.rightSide != rightSide;
}
