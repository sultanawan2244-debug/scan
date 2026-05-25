import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

Widget actionButton(
  String label,
  VoidCallback? onTap,
  Color color,
  AppColors colors, {
  bool outlined = false,
  bool filled = false,
  bool disabled = false,
}) {
  final bg = filled ? color : (outlined ? Colors.transparent : color);
  final fg = filled
      ? (color.computeLuminance() > 0.5
          ? const Color(0xFF0D1117)
          : Colors.white)
      : (outlined ? color : Colors.white);
  final borderColor = outlined ? color : bg;
  return Material(
    color: bg,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: disabled ? null : onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: outlined ? 2 : 0),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: disabled ? fg.withOpacity(0.35) : fg,
          ),
        ),
      ),
    ),
  );
}
