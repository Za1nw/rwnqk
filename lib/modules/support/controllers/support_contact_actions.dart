import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';
import 'package:url_launcher/url_launcher.dart';

abstract final class SupportContactActions {
  static Future<void> showContactOptions(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.card,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تواصل معنا',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.foreground,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              _ContactOptionTile(
                icon: Icons.support_agent_rounded,
                title: 'خدمة العملاء عبر واتساب',
                subtitle: FirebaseRemoteConfigService
                    .instance
                    .current
                    .supportWhatsapp,
                onTap: () {
                  Navigator.pop(sheetContext);
                  launchWhatsApp();
                },
              ),
              _ContactOptionTile(
                icon: Icons.language_rounded,
                title: 'مواقع التواصل الاجتماعي',
                subtitle: 'تابع حسابات رَوْنَقُك الرسمية',
                onTap: () {
                  Navigator.pop(sheetContext);
                  AppNav.toNamed(AppRoutes.socialMedia);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<void> launchWhatsApp() async {
    final rc = FirebaseRemoteConfigService.instance.current;
    final phone = rc.supportWhatsapp.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.isEmpty) {
      AppNotifier.error(
        'خدمة التواصل عبر واتساب غير متاحة مؤقتاً.',
        isKey: false,
      );
      return;
    }
    final uri = Uri.https('wa.me', '/$phone', {
      'text': rc.supportWhatsappPrefillAr,
    });
    await _launch(uri);
  }

  static Future<void> callCustomerService() async {
    final phone = FirebaseRemoteConfigService.instance.current.supportPhone
        .trim();
    if (phone.isEmpty) {
      AppNotifier.error(
        'رقم الاتصال بخدمة العملاء غير متاح حالياً.',
        isKey: false,
      );
      return;
    }
    await _launch(Uri(scheme: 'tel', path: phone));
  }

  static Future<void> launchSocial(String rawUrl) async {
    final url = rawUrl.trim();
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !{'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty) {
      AppNotifier.info('هذا الحساب غير متاح حالياً.', isKey: false);
      return;
    }
    await _launch(uri);
  }

  static Future<void> _launch(Uri uri) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        AppNotifier.error('تعذر فتح الرابط على هذا الجهاز.', isKey: false);
      }
    } catch (error, stackTrace) {
      debugPrint(
        '[SupportContactActions] Could not open external link: $error\n$stackTrace',
      );
      AppNotifier.error(
        'تعذر فتح الرابط. تحقق من تثبيت التطبيق المناسب.',
        isKey: false,
      );
    }
  }
}

class _ContactOptionTile extends StatelessWidget {
  const _ContactOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: CircleAvatar(
        backgroundColor: context.primary.withValues(alpha: .10),
        child: Icon(icon, color: context.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    );
  }
}
