import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/profile_avatar.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// بطاقة الملف الشخصي الموحدة للوضعين النهاري والليلي
/// تصميم هادئ بدون توهج أو ظلال أو إطار ذهبي، بنفس الهوية في جميع الأوضاع
class SettingsUserHeader extends StatelessWidget {
  final String name;
  final String phone;
  final String? avatarPath;
  final String? avatarUrl;
  final bool isVerified;
  final VoidCallback? onEdit;
  final VoidCallback? onTap;

  const SettingsUserHeader({
    super.key,
    required this.name,
    required this.phone,
    this.avatarPath,
    this.avatarUrl,
    this.isVerified = true,
    this.onEdit,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedName = name.trim();
    final firstOnly = trimmedName.split(RegExp(r'\s+')).first;
    final displayName = firstOnly.isEmpty ? 'مستخدم رَوْنَقُك' : firstOnly;
    final displayPhone = phone.trim().isEmpty
        ? 'لم يتم ربط رقم الهاتف'
        : phone.trim();
    final hasPhone = phone.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: BrandColors.burgundy,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1.0,
            ),
          ),
          child: Stack(
            children: [
              // لمسة هندسية هادئة مسطحة (بدون توهج أو ضبابية)
              PositionedDirectional(
                top: -28,
                end: -24,
                child: IgnorePointer(
                  child: Container(
                    width: 108,
                    height: 108,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                bottom: -36,
                end: 26,
                child: IgnorePointer(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.06),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
              ),

              InkWell(
                onTap: onTap ?? () => AppNav.toNamed(AppRoutes.profile),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // الصورة الشخصية داخل حلقة بيضاء خفيفة متناسقة
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                            width: 1.2,
                          ),
                        ),
                        child: ProfileAvatar(
                          name: displayName,
                          imagePath: avatarPath,
                          imageUrl: avatarUrl,
                          size: 54,
                          fontSize: 21,
                          backgroundColor: BrandColors.burgundyDark,
                          textColor: Colors.white,
                          showBorder: false,
                        ),
                      ),
                      const SizedBox(width: 14),

                      // الاسم مع علامة التوثيق ورقم الهاتف باتجاه LTR واضح
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextTheme.cairo(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      height: 1.2,
                                    ),
                                  ),
                                ),
                                if (isVerified && hasPhone) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 16,
                                    color: Color(0xFF6EE7B7),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.phone_iphone_rounded,
                                  size: 13.5,
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Directionality(
                                    textDirection: hasPhone
                                        ? TextDirection.ltr
                                        : Directionality.of(context),
                                    child: Text(
                                      displayPhone,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextTheme.cairo(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white.withValues(
                                          alpha: 0.84,
                                        ),
                                        letterSpacing: hasPhone ? 0.3 : 0,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // زر تعديل الحساب المسطح بألوان ثابتة عالية التباين
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap:
                              onEdit ??
                              () => AppNav.toNamed(AppRoutes.editProfile),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 14,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  Tk.commonEdit.tr,
                                  style: AppTextTheme.cairo(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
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
