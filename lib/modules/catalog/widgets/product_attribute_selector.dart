import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/modules/catalog/data/models/product_attribute_group.dart';

/// مكون تفاعلي متكيف لعرض واختيار خصائص المنتج (ألوان، مقاسات، صور، نصوص/أرقام)
/// مع وضع زر دليل المقاسات مباشرة بجوار عنوان خاصية المقاس عند توفره.
class ProductAttributeSelector extends StatelessWidget {
  final List<ProductAttributeGroup> groups;
  final Map<String, String> selectedAttributes;
  final void Function(String groupId, String optionId)? onSelect;
  final bool Function(String groupId, String optionId)? isOptionCompatible;
  final bool Function(String groupId, String optionId)? isOptionInStock;
  final bool hasSizeGuide;
  final VoidCallback? onSizeGuideTap;
  final double groupSpacing;

  const ProductAttributeSelector({
    super.key,
    required this.groups,
    required this.selectedAttributes,
    this.onSelect,
    this.isOptionCompatible,
    this.isOptionInStock,
    this.hasSizeGuide = false,
    this.onSizeGuideTap,
    this.groupSpacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < groups.length; i++) ...[
          _AttributeGroupBlock(
            group: groups[i],
            selectedOptionId: selectedAttributes[groups[i].id],
            onSelect: onSelect,
            isOptionCompatible: isOptionCompatible,
            isOptionInStock: isOptionInStock,
            showSizeGuide:
                groups[i].isSizeGroup && hasSizeGuide && onSizeGuideTap != null,
            onSizeGuideTap: onSizeGuideTap,
          ),
          if (i < groups.length - 1) SizedBox(height: groupSpacing),
        ],
      ],
    );
  }
}

class _AttributeGroupBlock extends StatelessWidget {
  final ProductAttributeGroup group;
  final String? selectedOptionId;
  final void Function(String groupId, String optionId)? onSelect;
  final bool Function(String groupId, String optionId)? isOptionCompatible;
  final bool Function(String groupId, String optionId)? isOptionInStock;
  final bool showSizeGuide;
  final VoidCallback? onSizeGuideTap;

  const _AttributeGroupBlock({
    required this.group,
    required this.selectedOptionId,
    this.onSelect,
    this.isOptionCompatible,
    this.isOptionInStock,
    required this.showSizeGuide,
    this.onSizeGuideTap,
  });

  ProductAttributeOption? get _selectedOption {
    for (final opt in group.options) {
      if (opt.id == selectedOptionId || opt.label == selectedOptionId) {
        return opt;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selectedOpt = _selectedOption;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      group.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.foreground,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (selectedOpt != null) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        ': ${selectedOpt.label.tr}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (showSizeGuide && onSizeGuideTap != null) ...[
              const SizedBox(width: 8),
              _InlineSizeGuideButton(onTap: onSizeGuideTap!),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (group.type == ProductAttributeType.color)
          _buildColorSwatches(context)
        else if (group.type == ProductAttributeType.image)
          _buildImageChips(context)
        else if (group.isSizeGroup)
          _buildSizePills(context)
        else
          _buildCompactTextChips(context),
      ],
    );
  }

  bool _isCompatible(ProductAttributeOption opt) {
    if (!opt.isAvailable) return false;
    return isOptionCompatible?.call(group.id, opt.id) ?? true;
  }

  bool _isInStock(ProductAttributeOption opt) {
    if (!opt.isAvailable) return false;
    return isOptionInStock?.call(group.id, opt.id) ?? true;
  }

  Widget _buildColorSwatches(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: group.options.map((opt) {
        final isSelected =
            opt.id == selectedOptionId || opt.label == selectedOptionId;
        final compatible = _isCompatible(opt);
        final inStock = _isInStock(opt);
        final enabled = compatible && inStock;
        final color = opt.colorValue;
        final isLightColor = color != null && color.computeLuminance() > 0.65;

        return Semantics(
          label: opt.label.tr,
          selected: isSelected,
          button: true,
          enabled: enabled,
          child: Tooltip(
            message: opt.label.tr,
            child: Opacity(
              opacity: enabled ? 1.0 : 0.42,
              child: InkWell(
                onTap: enabled
                    ? () {
                        HapticFeedback.selectionClick();
                        onSelect?.call(group.id, opt.id);
                      }
                    : null,
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 36,
                  height: 36,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? context.primary
                          : context.border.withValues(alpha: 0.45),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: color ?? context.muted,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == Colors.white || isLightColor
                            ? Colors.black12
                            : Colors.black.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: isSelected
                        ? Icon(
                            Icons.check_rounded,
                            size: 16,
                            color: isLightColor ? Colors.black87 : Colors.white,
                          )
                        : (!enabled
                              ? Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: isLightColor
                                      ? Colors.black54
                                      : Colors.white70,
                                )
                              : null),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSizePills(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: group.options.map((opt) {
        final isSelected =
            opt.id == selectedOptionId || opt.label == selectedOptionId;
        final compatible = _isCompatible(opt);
        final inStock = _isInStock(opt);
        final enabled = compatible && inStock;

        return Opacity(
          opacity: enabled ? 1.0 : 0.42,
          child: InkWell(
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    onSelect?.call(group.id, opt.id);
                  }
                : null,
            borderRadius: BorderRadius.circular(11),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minWidth: 50, minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? context.primary
                    : (enabled
                          ? context.card
                          : context.muted.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isSelected ? context.primary : context.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Text(
                opt.label.tr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected
                      ? context.primaryForeground
                      : (enabled
                            ? context.foreground
                            : context.mutedForeground),
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w800,
                  decoration: !enabled ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildImageChips(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: group.options.map((opt) {
        final isSelected =
            opt.id == selectedOptionId || opt.label == selectedOptionId;
        final compatible = _isCompatible(opt);
        final inStock = _isInStock(opt);
        final enabled = compatible && inStock;
        final imgUrl = (opt.imageUrl ?? '').trim();

        if (imgUrl.isEmpty) {
          return Opacity(
            opacity: enabled ? 1.0 : 0.45,
            child: InkWell(
              onTap: enabled
                  ? () {
                      HapticFeedback.selectionClick();
                      onSelect?.call(group.id, opt.id);
                    }
                  : null,
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? context.primary.withValues(alpha: 0.12)
                      : context.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? context.primary
                        : context.border.withValues(alpha: 0.5),
                    width: isSelected ? 1.6 : 1,
                  ),
                ),
                child: Text(
                  opt.label.tr,
                  style: TextStyle(
                    color: isSelected ? context.primary : context.foreground,
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                    decoration: !enabled ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ),
          );
        }

        return Semantics(
          label: opt.label.tr,
          selected: isSelected,
          button: true,
          enabled: enabled,
          child: Tooltip(
            message: opt.label.tr,
            child: Opacity(
              opacity: enabled ? 1.0 : 0.42,
              child: InkWell(
                onTap: enabled
                    ? () {
                        HapticFeedback.selectionClick();
                        onSelect?.call(group.id, opt.id);
                      }
                    : null,
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? context.primary
                          : context.border.withValues(alpha: 0.55),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      color: context.isDark ? context.card : Colors.white,
                      padding: const EdgeInsets.all(2),
                      child: AppNetworkImage(
                        url: imgUrl,
                        fit: BoxFit.contain,
                        backgroundColor: context.isDark
                            ? context.card
                            : Colors.white,
                        memCacheWidth: 200,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCompactTextChips(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: group.options.map((opt) {
        final isSelected =
            opt.id == selectedOptionId || opt.label == selectedOptionId;
        final compatible = _isCompatible(opt);
        final inStock = _isInStock(opt);
        final enabled = compatible && inStock;

        return Opacity(
          opacity: enabled ? 1.0 : 0.45,
          child: InkWell(
            onTap: enabled
                ? () {
                    HapticFeedback.selectionClick();
                    onSelect?.call(group.id, opt.id);
                  }
                : null,
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? context.primary.withValues(alpha: 0.12)
                    : context.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected
                      ? context.primary
                      : context.border.withValues(alpha: 0.5),
                  width: isSelected ? 1.4 : 1,
                ),
              ),
              child: Text(
                opt.label.tr,
                style: TextStyle(
                  color: isSelected ? context.primary : context.foreground,
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                  decoration: !enabled ? TextDecoration.lineThrough : null,
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _InlineSizeGuideButton extends StatelessWidget {
  final VoidCallback onTap;
  const _InlineSizeGuideButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: context.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.primary.withValues(alpha: 0.24)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.straighten_rounded, size: 13.5, color: context.primary),
            const SizedBox(width: 4),
            Text(
              Tk.productDetailsSizeGuide.tr,
              style: TextStyle(
                color: context.primary,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
