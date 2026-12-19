import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'brand_mark.dart';

/// Shared top bar with the CastiGrain wordmark and admin actions.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.onNotifications,
    required this.onProfile,
  });

  final VoidCallback onNotifications;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BrandMark(size: 40),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      'Casti',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                        letterSpacing: -0.5,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      'Grain',
                      style: TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                        letterSpacing: -0.5,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'RICE TRADING',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: AppTextSizes.caption,
                  fontWeight: AppFontWeights.medium,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _HeaderAction(
          icon: Icons.notifications_none_rounded,
          tooltip: 'Notifications',
          onTap: onNotifications,
          showBadge: true,
        ),
        const SizedBox(width: 8),
        _Avatar(onTap: onProfile),
      ],
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.showBadge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool showBadge;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: onTap,
          tooltip: tooltip,
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceMuted,
            foregroundColor: AppColors.ink,
            fixedSize: const Size(44, 44),
            shape: const CircleBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: Icon(icon, size: 20, color: AppColors.ink),
        ),
        if (showBadge)
          Positioned(
            top: 9,
            right: 9,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Admin profile',
      child: Material(
        color: AppColors.taupe,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Text(
                'A',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.cardTitle,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
