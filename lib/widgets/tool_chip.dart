import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

Widget toolChip(
  String label,
  bool active,
  VoidCallback onTap,
  AppColors colors, {
  bool small = false,
  bool ai = false,
  bool accent = false,
  bool green = false,
}) {
  Color bg = active ? colors.accent.withOpacity(0.12) : colors.bgSurface;
  Color fg = active ? colors.accent : colors.textSecondary;
  Color border = active ? colors.accent : colors.border;
  if (ai) {
    bg = const Color(0xFF8B5CF6);
    fg = Colors.white;
    border = const Color(0xFF7C4EF0);
  } else if (accent) {
    bg = colors.accent;
    fg = Colors.white;
    border = colors.accent;
  } else if (green) {
    bg = const Color(0xFF2ECC71);
    fg = const Color(0xFF0D1117);
    border = const Color(0xFF27AE60);
  }
  return Material(
    color: bg,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: small ? 10 : 12,
          vertical: small ? 4 : 6,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border, width: active ? 1.5 : 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: small ? 10 : 11,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
    ),
  );
}
