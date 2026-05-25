import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  final Color bgDeep, bgCard, bgSurface, textPrimary, textSecondary, textMuted,
      accent, border;

  AppColors(
    this.bgDeep,
    this.bgCard,
    this.bgSurface,
    this.textPrimary,
    this.textSecondary,
    this.textMuted,
    this.accent,
    this.border,
  );

  @override
  AppColors copyWith({
    Color? bgDeep,
    Color? bgCard,
    Color? bgSurface,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? border,
  }) {
    return AppColors(
      bgDeep ?? this.bgDeep,
      bgCard ?? this.bgCard,
      bgSurface ?? this.bgSurface,
      textPrimary ?? this.textPrimary,
      textSecondary ?? this.textSecondary,
      textMuted ?? this.textMuted,
      accent ?? this.accent,
      border ?? this.border,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      Color.lerp(bgDeep, other.bgDeep, t)!,
      Color.lerp(bgCard, other.bgCard, t)!,
      Color.lerp(bgSurface, other.bgSurface, t)!,
      Color.lerp(textPrimary, other.textPrimary, t)!,
      Color.lerp(textSecondary, other.textSecondary, t)!,
      Color.lerp(textMuted, other.textMuted, t)!,
      Color.lerp(accent, other.accent, t)!,
      Color.lerp(border, other.border, t)!,
    );
  }
}
