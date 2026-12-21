import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_breakpoints.dart';
import 'package:rwnaqk_frontend/core/widgets/app_network_image.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_empty_state.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_error_state.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_category_item.dart';
import 'package:rwnaqk_frontend/modules/home/data/models/home_product_item.dart';
import 'package:rwnaqk_frontend/modules/home/widgets/home_layout.dart';
import 'package:rwnaqk_frontend/modules/search/providers/search_providers.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة الفئات الرئيسية والفرعية بتصميم بطاقات فاخرة متجاوبة.
class CategoriesView extends ConsumerStatefulWidget {
  const CategoriesView({super.key});

  @override
  ConsumerState<CategoriesView> createState() => _CategoriesViewState();
}

class _CategoriesViewState extends ConsumerState<CategoriesView> {
  final List<HomeCategoryItem> _path = [];
  final Map<String, List<HomeCategoryItem>> _levels = {};
  bool _isLoading = true;
  String? _error;

  String get _currentKey => _path.isEmpty ? 'root' : _path.last.id;
  HomeCategoryItem? get _currentParent => _path.isEmpty ? null : _path.last;
  List<HomeCategoryItem> get _currentItems => _levels[_currentKey] ?? const [];

  @override
  void initState() {
    super.initState();
    _loadLevel(parentId: null);
  }

  Future<void> _loadLevel({
    required String? parentId,
    bool forceRefresh = false,
  }) async {
    final key = parentId ?? 'root';
    if (!forceRefresh && _levels.containsKey(key)) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final repo = ref.read(productsRepositoryProvider);
      var cats = await repo.getCategories(
        parentId: parentId ?? 'null',
        forceRefresh: forceRefresh,
      );
      if (parentId == null && cats.isEmpty) {
        final all = await repo.getCategories(forceRefresh: forceRefresh);
        final roots = all
            .where((c) => c.parentId == null || c.parentId!.isEmpty || c.parentId == 'null')
            .toList();
        cats = roots.isNotEmpty ? roots : all;
      }

      if (!mounted) return;
      setState(() {
        _levels[key] = cats;
        _isLoading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'تعذر تحميل الفئات حالياً';
      });
    }
  }

  Future<void> _onTapCategory(HomeCategoryItem category) async {
    if (!category.hasChildren) {
      _openCategoryProducts(category);
      return;
    }

    setState(() {
      _path.add(category);
    });
    await _loadLevel(parentId: category.id);

    if (!mounted) return;
    final children = _levels[category.id] ?? const [];
    if (children.isEmpty) {
      setState(() {
        _path.removeLast();
      });
      _openCategoryProducts(category);
    }
  }

  void _openCategoryProducts(HomeCategoryItem category) {
    AppNav.toNamed(
      AppRoutes.listing,
      arguments: {
        'title': category.name.tr,
        'source': 'category_${category.id}',
        'categoryId': category.id,
        'items': <HomeProductItem>[],
      },
    );
  }

  void _goBackOneLevel() {
    if (_path.isEmpty) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _path.removeLast();
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final title = _currentParent != null
        ? _currentParent!.name.tr
        : Tk.homeCategories.tr;

    return PopScope(
      canPop: _path.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _goBackOneLevel();
      },
      child: Scaffold(
        backgroundColor: context.background,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final hPadding = HomeLayout.horizontalPadding(w);
              final contentW = (w - (hPadding * 2)).clamp(
                0.0,
                HomeLayout.maxContentWidth,
              );
              final cols = AppBreakpoints.productGridColumns(contentW);

              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPadding, 10, hPadding, 10),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: HomeLayout.maxContentWidth,
                        ),
                        child: Row(
                          children: [
                            AppActionIconButton(
                              icon: isRtl
                                  ? Icons.arrow_forward_ios_rounded
                                  : Icons.arrow_back_ios_new_rounded,
                              onTap: _goBackOneLevel,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.foreground,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                            AppActionIconButton(
                              icon: Icons.search_rounded,
                              onTap: () {
                                ref
                                    .read(productSearchProvider.notifier)
                                    .clearQuery();
                                AppNav.toNamed(AppRoutes.search);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_currentParent != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPadding, 0, hPadding, 12),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: HomeLayout.maxContentWidth,
                          ),
                          child: _ViewAllParentBanner(
                            category: _currentParent!,
                            onTap: () => _openCategoryProducts(_currentParent!),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      color: context.primary,
                      backgroundColor: context.card,
                      onRefresh: () => _loadLevel(
                        parentId: _currentParent?.id,
                        forceRefresh: true,
                      ),
                      child: _buildBody(context, hPadding, cols),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, double hPadding, int cols) {
    if (_isLoading && _currentItems.isEmpty) {
      return GridView.builder(
        padding: EdgeInsets.fromLTRB(hPadding, 4, hPadding, 28),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.92,
        ),
        itemCount: 6,
        itemBuilder: (_, _) => Container(
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.border.withValues(alpha: 0.4)),
          ),
        ),
      );
    }

    if (_error != null && _currentItems.isEmpty) {
      return AppErrorState(
        title: _error!,
        onRetry: () => _loadLevel(
          parentId: _currentParent?.id,
          forceRefresh: true,
        ),
      );
    }

    if (_currentItems.isEmpty) {
      return const AppEmptyState(
        icon: Icons.category_outlined,
        title: 'لا توجد فئات متاحة حالياً',
        subtitle: 'جرّب التحديث أو العودة للصفحة الرئيسية',
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: HomeLayout.maxContentWidth,
        ),
        child: GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(hPadding, 4, hPadding, 28),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.88,
          ),
          itemCount: _currentItems.length,
          itemBuilder: (context, index) {
            final item = _currentItems[index];
            return _LuxuryCategoryCard(
              category: item,
              onTap: () => _onTapCategory(item),
            );
          },
        ),
      ),
    );
  }
}

class _ViewAllParentBanner extends StatelessWidget {
  final HomeCategoryItem category;
  final VoidCallback onTap;

  const _ViewAllParentBanner({
    required this.category,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            gradient: BrandGradients.royalBurgundy,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: BrandColors.gold.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.grid_view_rounded, color: Colors.white, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'عرض جميع منتجات ${category.name.tr}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              Icon(
                isRtl
                    ? Icons.arrow_back_ios_new_rounded
                    : Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LuxuryCategoryCard extends StatelessWidget {
  final HomeCategoryItem category;
  final VoidCallback onTap;

  const _LuxuryCategoryCard({
    required this.category,
    required this.onTap,
  });

  IconData _iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('فساتين') || lower.contains('ملابس') || lower.contains('dress')) {
      return Icons.checkroom_rounded;
    }
    if (lower.contains('أحذية') || lower.contains('احذية') || lower.contains('shoe')) {
      return Icons.hiking_rounded;
    }
    if (lower.contains('حقائب') || lower.contains('شنط') || lower.contains('bag')) {
      return Icons.shopping_bag_rounded;
    }
    if (lower.contains('إكسسوار') || lower.contains('اكسسوار') || lower.contains('jewel')) {
      return Icons.diamond_rounded;
    }
    if (lower.contains('عطور') || lower.contains('عطر') || lower.contains('perfume')) {
      return Icons.local_florist_rounded;
    }
    if (lower.contains('ساعات') || lower.contains('ساعة') || lower.contains('watch')) {
      return Icons.watch_rounded;
    }
    if (lower.contains('نساء') || lower.contains('نسائ') || lower.contains('women')) {
      return Icons.woman_rounded;
    }
    if (lower.contains('رجال') || lower.contains('رجالي') || lower.contains('men')) {
      return Icons.man_rounded;
    }
    return Icons.category_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final hasValidImage =
        category.imageUrls.isNotEmpty &&
        category.imageUrls.first.isNotEmpty &&
        !category.imageUrls.first.contains('defaults/category.png');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark
                  ? BrandColors.gold.withValues(alpha: 0.22)
                  : BrandColors.burgundy.withValues(alpha: 0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.05),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (hasValidImage)
                      AppNetworkImage(
                        url: category.imageUrls.first,
                        fit: BoxFit.cover,
                        errorWidget: _FallbackIconBox(icon: _iconFor(category.name)),
                      )
                    else
                      _FallbackIconBox(icon: _iconFor(category.name)),
                    if (category.hasChildren)
                      PositionedDirectional(
                        top: 8,
                        end: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Icon(
                            Icons.account_tree_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.foreground,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (category.count > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${category.count} منتج',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.mutedForeground,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FallbackIconBox extends StatelessWidget {
  final IconData icon;
  const _FallbackIconBox({required this.icon});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF3A031D), const Color(0xFF210110)]
              : [
                  BrandColors.burgundy.withValues(alpha: 0.08),
                  BrandColors.gold.withValues(alpha: 0.14),
                ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 38,
        color: isDark ? BrandColors.gold : BrandColors.burgundy,
      ),
    );
  }
}
