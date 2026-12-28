import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_banner_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/banner_navigation.dart';

/// بطاقة إعلان مدمجة داخل تدفق المنتجات (أو صفحة التخفيضات) تعتمد على بيانات [HomeBannerItem] الحالية.
/// لا تطلب API إضافياً، وتنسحب بصمت إذا لم تتوفر بيانات صالحة أو فشل تحميل الصورة دون نص بديل.
class ListingInlineAdCard extends StatelessWidget {
  final HomeBannerItem banner;
  final double height;
  final VoidCallback? onTap;

  const ListingInlineAdCard({
    super.key,
    required this.banner,
    this.height = 132,
    this.onTap,
  });

  static HomeBannerItem? pickForListing(
    List<HomeBannerItem> banners, {
    String? currentCategoryId,
  }) {
    if (!FirebaseRemoteConfigService
        .instance
        .current
        .featureListingInlineAdsEnabled) {
      return null;
    }
    final valid = banners.where((b) {
      final hasImage = b.imageUrl.trim().isNotEmpty;
      final hasTitle = b.titleKey.tr.trim().isNotEmpty;
      return hasImage || hasTitle;
    }).toList();

    if (valid.isEmpty) return null;

    if (currentCategoryId != null && currentCategoryId.isNotEmpty) {
      final other = valid.where(
        (b) => !(b.linkType == 'category' && b.linkValue == currentCategoryId),
      );
      if (other.isNotEmpty) return other.first;
    }

    return valid.first;
  }

  void _handleTap(BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }
    handleBannerTap(banner, context: context);
  }

  @override
  Widget build(BuildContext context) {
    final title = banner.titleKey.tr.trim();
    final subtitle = banner.subtitleKey.tr.trim();
    final badge = banner.badgeKey.tr.trim();
    final hasImage = banner.imageUrl.trim().isNotEmpty;
    final hasText = title.isNotEmpty || subtitle.isNotEmpty;

    if (!hasImage && !hasText) {
      return const SizedBox.shrink();
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _handleTap(context),
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: BrandGradients.royalBurgundy,
            border: Border.all(
              color: context.isDark
                  ? BrandColors.gold.withValues(alpha: 0.32)
                  : context.border,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasImage)
                AppNetworkImage(
                  url: banner.imageUrl,
                  fit: BoxFit.cover,
                  backgroundColor: Colors.transparent,
                ),
              // تدرج لوني خفيف يضمن وضوح النص العربي فوق الصورة
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      BrandColors.burgundyDark.withValues(alpha: 0.88),
                      BrandColors.burgundy.withValues(alpha: 0.58),
                      Colors.black.withValues(alpha: 0.20),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: BrandColors.gold,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            badge.isNotEmpty ? badge : 'إعلان',
                            style: const TextStyle(
                              color: BrandColors.lightText,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              PositionedDirectional(
                end: 12,
                bottom: 12,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
