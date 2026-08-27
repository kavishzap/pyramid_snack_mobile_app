import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class AppBrandLogo extends StatelessWidget {
  const AppBrandLogo({
    super.key,
    this.size = 88,
    this.borderRadius = 22,
  });

  static const assetPath = 'assets/lokalpos.png';

  /// Height of the wordmark. Width follows the image aspect ratio.
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        assetPath,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => SizedBox(
          width: size,
          height: size,
          child: ColoredBox(
            color: AppColors.surfaceMuted,
            child: Icon(
              Icons.storefront_rounded,
              size: size * 0.45,
              color: AppColors.textTertiary,
            ),
          ),
        ),
      ),
    );
  }
}
