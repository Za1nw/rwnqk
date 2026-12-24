import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/utils/app_date_utils.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_dialog_shell.dart';

import '../data/models/app_notification_item.dart';

class NotificationDetailsDialog extends StatelessWidget {
  const NotificationDetailsDialog({super.key, required this.notification});

  final AppNotificationItem notification;

  @override
  Widget build(BuildContext context) {
    final hasImage = notification.imageUrl?.startsWith('https://') ?? false;
    final dateText = notification.createdAt != null
        ? AppDateUtils.formatYmd(notification.createdAt!)
        : null;

    return AppDialogShell(
      title: notification.title,
      subtitle: dateText,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasImage) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  notification.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    color: context.muted,
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: context.mutedForeground,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (notification.body.trim().isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.muted.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.border,
                ),
              ),
              child: Text(
                notification.body,
                style: TextStyle(
                  color: context.foreground,
                  fontSize: 13.8,
                  height: 1.55,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 16),
          AppButton(
            text: 'إغلاق',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
