import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_sectioned_page.dart';
import 'package:rwnaqk_frontend/modules/support/controllers/support_contact_actions.dart';

class SocialMediaScreen extends StatelessWidget {
  const SocialMediaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rcService = FirebaseRemoteConfigService.instance;

    return StreamBuilder<AppRemoteConfig>(
      stream: rcService.configStream,
      initialData: rcService.current,
      builder: (context, snapshot) {
        final config = snapshot.data ?? rcService.current;
        final activeLinks = config.activeSocialLinks;
        final whatsappNumber = config.supportWhatsapp;

        const catalog = <({String key, String label, IconData icon})>[
          (
            key: 'instagram',
            label: 'إنستغرام',
            icon: Icons.camera_alt_outlined,
          ),
          (key: 'facebook', label: 'فيسبوك', icon: Icons.facebook_rounded),
          (key: 'tiktok', label: 'تيك توك', icon: Icons.music_note_rounded),
          (
            key: 'youtube',
            label: 'يوتيوب',
            icon: Icons.play_circle_outline_rounded,
          ),
          (key: 'threads', label: 'ثريدز', icon: Icons.alternate_email_rounded),
          (key: 'x', label: 'إكس', icon: Icons.close_rounded),
          (
            key: 'snapchat',
            label: 'سناب شات',
            icon: Icons.chat_bubble_outline_rounded,
          ),
        ];

        final socialLinks = <_SocialLink>[
          for (final item in catalog)
            if ((activeLinks[item.key] ?? '').isNotEmpty)
              _SocialLink(item.label, item.icon, activeLinks[item.key]!),
          if (whatsappNumber.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty)
            const _SocialLink.whatsApp(),
        ];

        return AppSectionedPage(
          title: 'مواقع التواصل',
          onBack: AppNav.back,
          trailingIcon: Icons.share_outlined,
          children: [
            const SizedBox(height: 24),
            Center(
              child: Image.asset(
                isDark
                    ? 'assets/logos/dark/Primary Logo.png'
                    : 'assets/logos/light/Primary Logo.png',
                width: 190,
                height: 90,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'حساباتنا الرسمية\nعلى مواقع التواصل',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.foreground,
                fontSize: 22,
                height: 1.45,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 26),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 600 ? 4 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: socialLinks.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: cols == 4 ? 1.25 : 1.2,
                  ),
                  itemBuilder: (context, index) {
                    final link = socialLinks[index];
                    return Material(
                      color: context.card,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: link.isWhatsApp
                            ? SupportContactActions.launchWhatsApp
                            : () =>
                                  SupportContactActions.launchSocial(link.url),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(link.icon, color: context.primary, size: 32),
                            const SizedBox(height: 10),
                            Text(
                              link.name,
                              style: TextStyle(
                                color: context.foreground,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 22),
            Text(
              'تابعنا لتصلك أحدث عروضنا ومنتجاتنا، وشاركنا لحظاتك مع رَوْنَقُك.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 12.5,
                height: 1.6,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

class _SocialLink {
  const _SocialLink(this.name, this.icon, this.url) : isWhatsApp = false;

  const _SocialLink.whatsApp()
    : name = 'واتساب',
      icon = Icons.chat_rounded,
      url = '',
      isWhatsApp = true;

  final String name;
  final IconData icon;
  final String url;
  final bool isWhatsApp;
}
