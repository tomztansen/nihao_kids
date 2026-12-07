import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class KidButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final Color color;
  final IconData? icon;
  final String? emoji;
  final double height;
  final double fontSize;

  const KidButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.color = AppColors.secondaryGreen,
    this.icon,
    this.emoji,
    this.height = 52,
    this.fontSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: AppColors.readableOn(color),
          minimumSize: Size(48, height),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            if (emoji != null) ...[
              ExcludeSemantics(child: Text(emoji!)),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(text, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}
