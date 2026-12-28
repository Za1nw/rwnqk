import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/constants/local_storage_keys.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart'
    show sharedPreferencesInstanceProvider;
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// شريط التنبيهات التشغيلية والموسمية المدار عن بُعد عبر Firebase Remote Config.
///
/// يظهر في المواضع المحددة (`home`, `cart`, `checkout`, أو `all`) مع دعم الإخفاء الاختياري لكل معرف `id`.
class OperationalBannerCard extends ConsumerStatefulWidget {
  const OperationalBannerCard({
    super.key,
    required this.placement,
    this.margin = const EdgeInsets.only(bottom: 14),
  });

  final String placement;
  final EdgeInsetsGeometry margin;

  @override
  ConsumerState<OperationalBannerCard> createState() =>
      _OperationalBannerCardState();
}

class _OperationalBannerCardState extends ConsumerState<OperationalBannerCard> {
  String? _sessionDismissedKey;

  SharedPreferences? _tryReadPrefs() {
    try {
      return ref.read(sharedPreferencesInstanceProvider);
    } catch (_) {
      return null;
    }
  }

  Future<void> _dismiss(OperationalBannerConfig banner) async {
    final key = banner.id.isNotEmpty ? banner.id : banner.textAr;
    setState(() => _sessionDismissedKey = key);
    if (banner.id.isNotEmpty) {
      try {
        final prefs = _tryReadPrefs() ?? await SharedPreferences.getInstance();
        await prefs.setString(
          LocalStorageKeys.dismissedOperationalBannerId,
          banner.id,
        );
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final banner = ref.watch(
      remoteConfigProvider.select((c) => c.operationalBanner),
    );
    if (!banner.shouldShowOn(widget.placement)) {
      return const SizedBox.shrink();
    }

    final dismissKey = banner.id.isNotEmpty ? banner.id : banner.textAr;
    if (banner.dismissible) {
      if (_sessionDismissedKey == dismissKey) {
        return const SizedBox.shrink();
      }
      if (banner.id.isNotEmpty) {
        final persistedDismissed = _tryReadPrefs()?.getString(
          LocalStorageKeys.dismissedOperationalBannerId,
        );
        if (persistedDismissed == banner.id) {
          return const SizedBox.shrink();
        }
      }
    }

    final isDark = context.isDark;
    final severity = banner.severity.toLowerCase();
    final Color accent;
    final IconData icon;
    switch (severity) {
      case 'warning':
        accent = context.warning;
        icon = Icons.warning_amber_rounded;
        break;
      case 'promo':
        accent = isDark ? BrandColors.gold : BrandColors.burgundy;
        icon = Icons.local_offer_rounded;
        break;
      default:
        accent = isDark ? BrandColors.gold : context.primary;
        icon = Icons.campaign_rounded;
        break;
    }

    final Color surfaceColor = isDark
        ? context.card
        : accent.withValues(alpha: 0.06);
    final Color borderColor = isDark
        ? (severity == 'info'
              ? context.border
              : accent.withValues(alpha: 0.28))
        : accent.withValues(alpha: 0.22);

    return Container(
      width: double.infinity,
      margin: widget.margin,
      padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.14 : 0.11),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              banner.textAr,
              style: AppTextTheme.cairo(
                color: context.foreground,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.45,
              ),
            ),
          ),
          if (banner.dismissible)
            IconButton(
              onPressed: () => _dismiss(banner),
              icon: Icon(
                Icons.close_rounded,
                size: 18,
                color: context.mutedForeground,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: 'إغلاق',
            ),
        ],
      ),
    );
  }
}
