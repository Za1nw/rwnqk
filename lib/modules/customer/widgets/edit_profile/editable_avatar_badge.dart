import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/app_env.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';

/// ويدجت الصورة الشخصية القابلة للتعديل والرفع
class EditableAvatarBadge extends StatelessWidget {
  final String name;
  final String avatarPath;
  final String avatarUrl;
  final bool isUploading;
  final Function(ImageSource) onPickImage;

  const EditableAvatarBadge({
    super.key,
    required this.name,
    required this.avatarPath,
    required this.avatarUrl,
    required this.isUploading,
    required this.onPickImage,
  });

  void _showImageSourceSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ctx.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: ctx.border,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ctx.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'تغيير الصورة الشخصية',
                  style: AppTextTheme.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: ctx.foreground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'اختر صورة تعكس أناقتك ومكانتك في رونق',
                  style: AppTextTheme.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ctx.mutedForeground,
                  ),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: ctx.muted,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.camera_alt_outlined,
                      color: ctx.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'التقاط صورة بالكاميرا',
                    style: AppTextTheme.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ctx.foreground,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onPickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: ctx.muted,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: ctx.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'اختيار من معرض الصور',
                    style: AppTextTheme.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ctx.foreground,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onPickImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasFile = avatarPath.trim().isNotEmpty;
    var safeUrl = avatarUrl.trim();
    if (safeUrl.contains('format=svg')) {
      safeUrl = safeUrl.replaceAll('format=svg', 'format=png');
    }
    if (AppEnv.apiBaseUrl.contains('10.0.2.2')) {
      safeUrl = safeUrl
          .replaceFirst('http://localhost:8000', 'http://10.0.2.2:8000')
          .replaceFirst('http://127.0.0.1:8000', 'http://10.0.2.2:8000');
    }
    final isSvg = safeUrl.toLowerCase().endsWith('.svg');
    final isUiAvatar = safeUrl.contains('ui-avatars.com');
    final hasRealNetworkImage = safeUrl.isNotEmpty && !isSvg && !isUiAvatar;

    final trimmedName = name.trim();
    final firstWord = trimmedName.split(RegExp(r'\s+')).first;
    final initial = firstWord.runes.isNotEmpty
        ? String.fromCharCode(firstWord.runes.first).toUpperCase()
        : 'ر';

    return Center(
      child: GestureDetector(
        onTap: isUploading ? null : () => _showImageSourceSheet(context),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.border, width: 1.8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(3.0),
                child: ClipOval(
                  child: Container(
                    color: context.muted,
                    alignment: Alignment.center,
                    child: isUploading
                        ? Center(
                            child: SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  context.primary,
                                ),
                              ),
                            ),
                          )
                        : hasFile
                        ? Image.file(
                            File(avatarPath),
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (_, _, _) =>
                                _InitialText(initial: initial),
                          )
                        : hasRealNetworkImage
                        ? AppNetworkImage(
                            url: safeUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            errorWidget: _InitialText(initial: initial),
                          )
                        : _InitialText(initial: initial),
                  ),
                ),
              ),
            ),

            // زر الكاميرا الصغير أسفل الصورة
            Positioned(
              bottom: 0,
              left: 4,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: context.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.background,
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.camera_alt_rounded,
                  size: 16,
                  color: context.primaryForeground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InitialText extends StatelessWidget {
  final String initial;

  const _InitialText({required this.initial});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initial,
        style: AppTextTheme.cairo(
          fontSize: 38,
          fontWeight: FontWeight.w900,
          color: context.primary,
          height: 1.1,
        ),
      ),
    );
  }
}
