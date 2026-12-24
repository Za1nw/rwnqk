import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/modules/checkout/data/models/wallet_company.dart';

class WalletCompaniesRow extends StatelessWidget {
  final List<WalletCompany> companies;
  final int? selectedIndex;
  final ValueChanged<int>? onChanged;

  const WalletCompaniesRow({
    super.key,
    required this.companies,
    this.selectedIndex,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: companies.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          return _CompanyAvatar(
            company: companies[i],
            selected: selectedIndex != null && selectedIndex == i,
            onTap: onChanged == null ? null : () => onChanged!(i),
          );
        },
      ),
    );
  }
}

class _CompanyAvatar extends StatelessWidget {
  final WalletCompany company;
  final bool selected;
  final VoidCallback? onTap;

  const _CompanyAvatar({
    required this.company,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasAsset =
        company.assetPath != null && company.assetPath!.trim().isNotEmpty;
    final hasLogoUrl =
        company.logoUrl != null && company.logoUrl!.trim().isNotEmpty;

    final isDark = context.isDark;
    final accent = context.primary;
    final border = selected ? accent : context.border;
    final bg = selected
        ? accent.withValues(alpha: isDark ? .16 : .10)
        : context.card;

    return Tooltip(
      message: company.name,
      child: GestureDetector(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: selected ? 2.0 : 1.0),
            boxShadow: context.isDark
                ? const []
                : [
                    BoxShadow(
                      color: context.shadow,
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected
                      ? accent.withValues(alpha: isDark ? .20 : .14)
                      : context.muted,
                  border: Border.all(
                    color: selected
                        ? accent.withValues(alpha: .40)
                        : border.withValues(alpha: .5),
                  ),
                ),
                child: Center(
                  child: hasLogoUrl
                      ? ClipOval(
                          child: Image.network(
                            company.logoUrl!,
                            width: 18,
                            height: 18,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              company.icon ?? Icons.account_balance,
                              size: 17,
                              color: selected
                                  ? accent
                                  : context.mutedForeground,
                            ),
                          ),
                        )
                      : hasAsset
                      ? ClipOval(
                          child: Image.asset(
                            company.assetPath!,
                            width: 18,
                            height: 18,
                            fit: BoxFit.cover,
                          ),
                        )
                      : Icon(
                          company.icon ?? Icons.account_balance,
                          size: 17,
                          color: selected
                              ? accent
                              : context.mutedForeground,
                        ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                company.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? accent
                      : context.foreground,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
