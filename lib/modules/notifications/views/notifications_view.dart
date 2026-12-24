import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/utils/app_date_utils.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/common/app_action_icon_button.dart';

import '../data/models/app_notification_item.dart';
import '../providers/notifications_providers.dart';
import '../services/fcm_notification_service.dart';

enum _NotificationFilter { all, unread, orders, offers }

class NotificationsView extends ConsumerStatefulWidget {
  const NotificationsView({super.key});

  @override
  ConsumerState<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends ConsumerState<NotificationsView> {
  bool _busy = false;
  _NotificationFilter _filter = _NotificationFilter.all;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      AppNotifier.errorFrom(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<AppNotificationItem> _applyFilter(List<AppNotificationItem> items) {
    return switch (_filter) {
      _NotificationFilter.all => items,
      _NotificationFilter.unread => items.where((e) => !e.isRead).toList(),
      _NotificationFilter.orders =>
        items.where((e) => e.type == 'order' || e.type == 'cart').toList(),
      _NotificationFilter.offers =>
        items
            .where(
              (e) =>
                  e.type == 'discount' ||
                  e.type == 'collection' ||
                  e.type == 'product' ||
                  e.type == 'general',
            )
            .toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);
    final unreadCount = state.asData?.value.unreadCount ?? 0;

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Column(
          children: [
            _ModernNotificationsHeader(
              unreadCount: unreadCount,
              busy: _busy,
              onBack: () => Navigator.of(context).maybePop(),
              onMarkAllRead: () => _run(notifier.markAllRead),
            ),
            if (state.hasValue && state.value!.items.isNotEmpty)
              _FilterChipsBar(
                selected: _filter,
                unreadCount: unreadCount,
                onChanged: (f) => setState(() => _filter = f),
              ),
            Expanded(
              child: state.when(
                loading: () => const _ModernLoadingView(),
                error: (_, _) =>
                    _ModernErrorView(onRetry: () => _run(notifier.refresh)),
                data: (page) {
                  final filtered = _applyFilter(page.items);
                  return RefreshIndicator(
                    color: context.primary,
                    onRefresh: () => _run(notifier.refresh),
                    child: page.items.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: constraints.maxHeight,
                                    ),
                                    child: const _ModernEmptyView(
                                      title: 'لا توجد إشعارات بعد',
                                      subtitle: 'عند وصول تحديثات طلباتك أو عروضنا الحصرية ستجدها هنا.',
                                    ),
                                  ),
                                ),
                          )
                        : filtered.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: constraints.maxHeight,
                                    ),
                                    child: const _ModernEmptyView(
                                      title: 'لا توجد نتائج في هذا التصنيف',
                                      subtitle: 'جرّب اختيار تصنيف آخر لعرض بقية الإشعارات.',
                                    ),
                                  ),
                                ),
                          )
                        : _GroupedNotificationsList(
                            items: filtered,
                            hasMore: page.page < page.lastPage,
                            busy: _busy,
                            onLoadMore: () => _run(notifier.loadMore),
                            onTapItem: (item) => _run(
                              () => ref
                                  .read(fcmNotificationServiceProvider)
                                  .openItem(item, fromHistory: true),
                            ),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModernNotificationsHeader extends StatelessWidget {
  final int unreadCount;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback onMarkAllRead;

  const _ModernNotificationsHeader({
    required this.unreadCount,
    required this.busy,
    required this.onBack,
    required this.onMarkAllRead,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          AppActionIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: onBack,
            backgroundColor: context.card,
            iconColor: context.foreground,
            borderColor: context.border,
            size: 42,
            radius: 14,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Text(
                  'الإشعارات',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: context.foreground,
                  ),
                ),
                if (unreadCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$unreadCount',
                      style: TextStyle(
                        color: context.primaryForeground,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          TextButton(
            onPressed: busy || unreadCount == 0 ? null : onMarkAllRead,
            style: TextButton.styleFrom(
              foregroundColor: context.primary,
              disabledForegroundColor: context.mutedForeground.withValues(
                alpha: 0.40,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: const Size(48, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'قراءة الكل',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipsBar extends StatelessWidget {
  final _NotificationFilter selected;
  final int unreadCount;
  final ValueChanged<_NotificationFilter> onChanged;

  const _FilterChipsBar({
    required this.selected,
    required this.unreadCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final chips = [
      (filter: _NotificationFilter.all, label: 'الكل'),
      (
        filter: _NotificationFilter.unread,
        label: unreadCount > 0 ? 'غير مقروء ($unreadCount)' : 'غير مقروء',
      ),
      (filter: _NotificationFilter.orders, label: 'الطلبات والسلة'),
      (filter: _NotificationFilter.offers, label: 'العروض والمنتجات'),
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final item = chips[i];
          final active = item.filter == selected;
          return ChoiceChip(
            label: Text(item.label),
            selected: active,
            showCheckmark: false,
            onSelected: (_) => onChanged(item.filter),
            labelStyle: TextStyle(
              color: active ? context.primaryForeground : context.foreground,
              fontSize: 12.5,
              fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            ),
            backgroundColor: context.card,
            selectedColor: context.primary,
            side: BorderSide(
              color: active ? context.primary : context.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          );
        },
      ),
    );
  }
}

class _GroupedNotificationsList extends StatelessWidget {
  final List<AppNotificationItem> items;
  final bool hasMore;
  final bool busy;
  final VoidCallback onLoadMore;
  final ValueChanged<AppNotificationItem> onTapItem;

  const _GroupedNotificationsList({
    required this.items,
    required this.hasMore,
    required this.busy,
    required this.onLoadMore,
    required this.onTapItem,
  });

  String _sectionLabel(DateTime? dt) {
    if (dt == null) return 'إشعارات';
    final now = DateTime.now();
    final local = dt.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(local.year, local.month, local.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'اليوم';
    if (diff == 1) return 'أمس';
    return 'سابقاً';
  }

  @override
  Widget build(BuildContext context) {
    final entries = <({String? header, AppNotificationItem? item})>[];
    String? lastHeader;
    for (final item in items) {
      final header = _sectionLabel(item.createdAt);
      if (header != lastHeader) {
        entries.add((header: header, item: null));
        lastHeader = header;
      }
      entries.add((header: null, item: item));
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: entries.length + (hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Center(
              child: TextButton.icon(
                onPressed: busy ? null : onLoadMore,
                icon: const Icon(Icons.expand_more_rounded, size: 20),
                label: Text(
                  busy ? 'جارٍ التحميل…' : 'تحميل المزيد',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          );
        }

        final entry = entries[index];
        if (entry.header != null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
            child: Text(
              entry.header!,
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          );
        }

        final item = entry.item!;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _ModernNotificationTile(
            item: item,
            disabled: busy,
            onTap: () => onTapItem(item),
          ),
        );
      },
    );
  }
}

class _ModernNotificationTile extends StatelessWidget {
  final AppNotificationItem item;
  final bool disabled;
  final VoidCallback onTap;

  const _ModernNotificationTile({
    required this.item,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.primary;
    final isUnread = !item.isRead;
    final meta = _notificationTypeMeta(context, item.type);
    final hasImage = item.imageUrl?.startsWith('https://') ?? false;
    final timeText = _formatTime(item.createdAt);

    return Semantics(
      button: true,
      label: item.title,
      child: Material(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: context.border,
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SquircleAvatar(
                      icon: meta.icon,
                      color: meta.color,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (isUnread) ...[
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isUnread
                                        ? context.foreground
                                        : context.foreground.withValues(
                                            alpha: 0.85,
                                          ),
                                    fontSize: 14,
                                    fontWeight: isUnread
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (timeText.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  timeText,
                                  style: TextStyle(
                                    color: context.mutedForeground,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (item.body.trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              item.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.mutedForeground,
                                fontSize: 12.5,
                                height: 1.45,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (hasImage) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      color: context.muted,
                      child: AspectRatio(
                        aspectRatio: 16 / 6.5,
                        child: Image.network(
                          item.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} د';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} س';
    return AppDateUtils.formatYmd(local);
  }
}

class _SquircleAvatar extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _SquircleAvatar({
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: context.muted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.border, width: 0.8),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}

class _ModernEmptyView extends StatelessWidget {
  final String title;
  final String subtitle;

  const _ModernEmptyView({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: context.muted,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: context.border),
              ),
              child: Icon(
                Icons.notifications_none_rounded,
                size: 36,
                color: context.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.foreground,
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.mutedForeground,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModernErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ModernErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 44, color: context.primary),
            const SizedBox(height: 12),
            Text(
              'تعذّر تحميل الإشعارات',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.foreground,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            AppButton(text: 'إعادة المحاولة', onPressed: onRetry),
          ],
        ),
      ),
    );
  }
}

class _ModernLoadingView extends StatelessWidget {
  const _ModernLoadingView();

  @override
  Widget build(BuildContext context) {
    final shimmer = context.muted;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: context.primary,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, _) => Container(
              height: 82,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: context.border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: shimmer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 140,
                          height: 13,
                          decoration: BoxDecoration(
                            color: shimmer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          height: 11,
                          decoration: BoxDecoration(
                            color: shimmer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

({IconData icon, Color color}) _notificationTypeMeta(
  BuildContext context,
  String type,
) {
  final primary = context.primary;
  return switch (type) {
    'product' => (icon: Icons.shopping_bag_rounded, color: primary),
    'collection' => (icon: Icons.grid_view_rounded, color: primary),
    'discount' => (icon: Icons.local_offer_rounded, color: BrandColors.burgundy),
    'order' => (icon: Icons.local_shipping_rounded, color: context.foreground),
    'cart' => (icon: Icons.shopping_cart_rounded, color: context.success),
    _ => (icon: Icons.notifications_rounded, color: primary),
  };
}
