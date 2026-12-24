import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_bottom_nav.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_confirm_dialog.dart';
import 'package:rwnaqk_frontend/modules/cart/providers/cart_providers.dart';
import 'package:rwnaqk_frontend/modules/cart/views/cart_view.dart';
import 'package:rwnaqk_frontend/modules/catalog/views/products_listing_view.dart';
import 'package:rwnaqk_frontend/modules/customer/views/settings_view.dart';
import 'package:rwnaqk_frontend/modules/home/providers/home_providers.dart';
import 'package:rwnaqk_frontend/modules/home/views/home_view.dart';
import 'package:rwnaqk_frontend/modules/orders/views/orders_view.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  /// مجموعة التبويبات التي زارها المستخدم فقط (التحميل الكسول لمنع طلبات الشبكة وإعادة البناء غير الضرورية عند فتح التطبيق)
  final Set<int> _activatedTabs = {0};
  bool _isExitDialogOpen = false;

  Future<void> _handleBackPress(int currentIndex) async {
    if (currentIndex != 0) {
      ref.read(mainNavigationProvider.notifier).changeTab(0);
      return;
    }

    if (_isExitDialogOpen) return;
    _isExitDialogOpen = true;
    try {
      final shouldExit = await AppConfirmDialog.show(
        title: Tk.appExitConfirmTitle.tr,
        message: Tk.appExitConfirmMessage.tr,
        confirmLabel: Tk.appExitConfirmAction.tr,
        cancelLabel: Tk.commonCancel.tr,
        icon: Icons.exit_to_app_rounded,
      );
      if (shouldExit == true && mounted) {
        await SystemNavigator.pop();
      }
    } finally {
      _isExitDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(mainNavigationProvider);
    final navNotifier = ref.read(mainNavigationProvider.notifier);

    // تفعيل التبويب المطلوب عند التنقل إليه لأول مرة
    _activatedTabs.add(currentIndex);

    final cartCount = ref.watch(cartProvider.select((s) => s.itemCount));
    final isAuthenticated =
        ref.watch(accountViewAccessProvider) ==
        AccountViewAccessState.authenticated;
    final customer = isAuthenticated
        ? ref.watch(currentCustomerProvider)
        : null;

    final pages = [
      const HomeScreen(),
      const ProductsListingScreen(
        hasBottomNav: true,
        initialArgs: {'title': 'منتجاتنا', 'source': 'all'},
      ),
      const OrdersScreen(hasBottomNav: true),
      const CartScreen(hasBottomNav: true),
      const SettingsScreen(),
    ];

    final fullName = customer?.fullName;
    final firstName = customer?.firstName;
    final String displayName = (fullName != null && fullName.isNotEmpty)
        ? fullName
        : ((firstName != null && firstName.isNotEmpty)
              ? firstName
              : Tk.appName.tr);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackPress(currentIndex);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: IndexedStack(
                  index: currentIndex,
                  children: List.generate(
                    pages.length,
                    (index) => _activatedTabs.contains(index)
                        ? pages[index]
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AppBottomNav(
                  currentIndex: currentIndex,
                  onChanged: (index) {
                    navNotifier.changeTab(index);
                  },
                  profileName: displayName,
                  profileAvatarPath: '',
                  profileAvatarUrl: customer?.avatarUrl ?? '',
                  cartBadgeCount: cartCount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
