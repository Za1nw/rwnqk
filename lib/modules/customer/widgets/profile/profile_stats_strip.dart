import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/customer_profile_providers.dart';

/// شريط المؤشرات التفاعلي للملف الشخصي (الطلبات، العناوين، المفضلة)
class ProfileStatsStrip extends StatelessWidget {
  final List<ProfileStatsItem> items;

  const ProfileStatsStrip({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: items
          .map((item) {
            final isLast = item == items.last;
            return Expanded(
              child: Container(
                margin: EdgeInsetsDirectional.only(end: isLast ? 0 : 10),
                decoration: BoxDecoration(
                  color: context.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: context.border,
                    width: 1,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: item.onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 8,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: context.muted,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              item.icon,
                              size: 16,
                              color: context.primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.value,
                            style: AppTextTheme.cairo(
                              color: context.foreground,
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.labelKey.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppTextTheme.cairo(
                              color: context.mutedForeground,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}
