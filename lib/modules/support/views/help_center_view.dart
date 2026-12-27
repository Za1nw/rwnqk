import 'package:flutter/material.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_sectioned_page.dart';
import 'package:rwnaqk_frontend/modules/support/controllers/support_contact_actions.dart';
import 'package:rwnaqk_frontend/modules/support/data/help_faq_items.dart';
import 'package:rwnaqk_frontend/modules/support/widgets/help_faq_card.dart';

/// شاشة مركز المساعدة والأسئلة الشائعة (تدعم التحديث الديناميكي عبر Remote Config مع احتياطي محلي).
class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rcService = FirebaseRemoteConfigService.instance;
    return StreamBuilder<AppRemoteConfig>(
      stream: rcService.configStream,
      initialData: rcService.current,
      builder: (context, snapshot) {
        final config = snapshot.data ?? rcService.current;
        final remoteFaqs = config.customFaqEntries;
        final effectiveFaqs = remoteFaqs.isNotEmpty
            ? remoteFaqs
                  .map(
                    (e) => HelpFaqItem(question: e.question, answer: e.answer),
                  )
                  .toList(growable: false)
            : helpFaqItems;

        return AppSectionedPage(
          title: 'مركز المساعدة',
          onBack: AppNav.back,
          trailingIcon: Icons.help_outline_rounded,
          children: [
            _HeroCard(
              title: config.helpCenterTitleAr,
              subtitle: config.helpCenterSubtitleAr,
            ),
            const SizedBox(height: 14),
            for (var index = 0; index < effectiveFaqs.length; index++) ...[
              HelpFaqCard(
                key: ValueKey('help-faq-$index'),
                question: effectiveFaqs[index].question,
                answer: effectiveFaqs[index].answer,
              ),
              if (index < effectiveFaqs.length - 1) const SizedBox(height: 10),
            ],
            const SizedBox(height: 16),
            Material(
              color: context.card,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => SupportContactActions.showContactOptions(context),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.support_agent_rounded, color: context.primary),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'ما زلت تحتاج للمساعدة؟ تواصل معنا',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Icon(Icons.chevron_left_rounded, color: context.primary),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.primary.withValues(alpha: .12), context.card],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.primary.withValues(alpha: .16)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            color: context.primary,
            size: 30,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.mutedForeground,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
