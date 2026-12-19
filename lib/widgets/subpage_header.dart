import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SubpageHeader extends StatelessWidget {
  const SubpageHeader({super.key, required this.title, this.onBack});

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onBack != null) ...[
          IconButton(
            onPressed: onBack,
            tooltip: 'Back',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceMuted,
              foregroundColor: AppColors.ink,
              fixedSize: const Size(42, 42),
              shape: const CircleBorder(),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(
              Icons.arrow_back_rounded,
              size: 20,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
            letterSpacing: -0.5,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}
