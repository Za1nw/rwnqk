import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_confirm_dialog.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/models/addresses_state.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/addresses_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/address_card.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/address_empty_state.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/customer_address_editor_sheet.dart';

/// شاشة إدارة عناوين الشحن والتوصيل الفاخرة للعميل (Addresses Screen) بتقنية Riverpod
class AddressesScreen extends ConsumerStatefulWidget {
  const AddressesScreen({super.key});

  @override
  ConsumerState<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends ConsumerState<AddressesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadAddresses());
    });
  }

  /// The notifier stores the failure in AddressesState; this method supervises
  /// the Future so the UI can render that state without leaking an async error.
  Future<void> _loadAddresses() async {
    try {
      await ref.read(addressesProvider.notifier).loadAddresses();
    } catch (error) {
      debugPrint(
        '[AddressesScreen] Address load failed (${error.runtimeType}).',
      );
    }
  }

  void _openAdd(BuildContext context) {
    CustomerAddressEditorSheet.show(
      context,
      onSave: (newAddress) async {
        try {
          await ref.read(addressesProvider.notifier).addAddress(newAddress);
          if (mounted) {
            AppToast.success(
              'تمت إضافة العنوان بنجاح',
              title: 'عناوين التوصيل',
            );
          }
          return true;
        } catch (e) {
          AppToast.error(
            'فشل حفظ العنوان على الخادم: $e',
            title: 'عناوين التوصيل',
          );
          return false;
        }
      },
    );
  }

  void _openEdit(BuildContext context, ShippingAddress item) {
    CustomerAddressEditorSheet.show(
      context,
      initialAddress: item,
      onSave: (updatedAddress) async {
        try {
          await ref
              .read(addressesProvider.notifier)
              .updateAddress(updatedAddress);
          if (mounted) {
            AppToast.success(
              'تم تحديث بيانات العنوان بنجاح',
              title: 'عناوين التوصيل',
            );
          }
          return true;
        } catch (e) {
          AppToast.error(
            'فشل تحديث العنوان على الخادم: $e',
            title: 'عناوين التوصيل',
          );
          return false;
        }
      },
    );
  }

  Future<void> _setDefault(String id) async {
    try {
      await ref.read(addressesProvider.notifier).setDefaultAddress(id);
      AppToast.success(
        'تم تعيين العنوان كافتراضي لتوصيل طلباتك',
        title: 'العنوان الافتراضي',
      );
    } catch (_) {
      AppToast.error(
        'تعذر تعيين العنوان الافتراضي',
        title: 'العنوان الافتراضي',
      );
    }
  }

  Future<void> _confirmDelete(ShippingAddress item) async {
    final confirmed = await AppConfirmDialog.show(
      title: 'حذف عنوان التوصيل',
      message:
          'هل أنت متأكد من رغبتك في حذف هذا العنوان نهائياً؟\n(${item.city} - ${item.address})',
      confirmLabel: 'نعم، حذف',
      cancelLabel: Tk.commonCancel.tr,
      icon: Icons.delete_outline_rounded,
      isDestructive: true,
    );

    if (confirmed == true) {
      try {
        await ref.read(addressesProvider.notifier).deleteAddress(item.id);
        AppToast.info('تم حذف العنوان بنجاح', title: 'عناوين التوصيل');
      } catch (_) {
        AppToast.error('تعذر حذف العنوان من الخادم', title: 'عناوين التوصيل');
      }
    }
  }

  Widget _buildAddressContent(BuildContext context, AddressesState state) {
    final addresses = state.addresses;
    if (state.isLoading && addresses.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.errorMessage != null && addresses.isEmpty) {
      return _AddressLoadFailure(onRetry: () => unawaited(_loadAddresses()));
    }
    if (addresses.isEmpty) {
      return AddressEmptyState(onAdd: () => _openAdd(context));
    }

    return Column(
      children: [
        if (state.errorMessage != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 0),
            child: _AddressLoadFailure(
              compact: true,
              onRetry: () => unawaited(_loadAddresses()),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final hPad = w >= 900 ? 28.0 : (w >= 520 ? 22.0 : 16.0);
              final cols = w >= 760 ? 2 : 1;

              if (cols == 1) {
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsetsDirectional.fromSTEB(hPad, 6, hPad, 100),
                  itemCount: addresses.length,
                  itemBuilder: (context, index) {
                    final item = addresses[index];
                    return AddressCard(
                      address: item,
                      onSetDefault: () => _setDefault(item.id),
                      onEdit: () => _openEdit(context, item),
                      onDelete: () => _confirmDelete(item),
                    );
                  },
                );
              }

              return ListView.separated(
                key: const ValueKey('addresses_wide_rows'),
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: EdgeInsetsDirectional.fromSTEB(hPad, 6, hPad, 100),
                itemCount: (addresses.length / cols).ceil(),
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, rowIndex) {
                  final start = rowIndex * cols;
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: List.generate(cols, (colIndex) {
                        final itemIndex = start + colIndex;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: colIndex == cols - 1 ? 0 : 14,
                            ),
                            child: itemIndex < addresses.length
                                ? AddressCard(
                                    address: addresses[itemIndex],
                                    onSetDefault: () =>
                                        _setDefault(addresses[itemIndex].id),
                                    onEdit: () => _openEdit(
                                      context,
                                      addresses[itemIndex],
                                    ),
                                    onDelete: () =>
                                        _confirmDelete(addresses[itemIndex]),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        );
                      }),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final addressesState = ref.watch(addressesProvider);

    return Scaffold(
      backgroundColor: context.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              children: [
                // ترويسة الصفحة مع زر الرجوع وزر إضافة عنوان جديد
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      _TopCircleButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'الرجوع',
                        onTap: AppNav.back,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Tk.addressesShippingAddress.tr,
                              style: AppTextTheme.cairo(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: context.foreground,
                              ),
                            ),
                            Text(
                              'إدارة مواقع استلام طلباتك وشحناتك',
                              style: AppTextTheme.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _TopCircleButton(
                        icon: Icons.add_location_alt_rounded,
                        tooltip: 'إضافة عنوان',
                        onTap: () => _openAdd(context),
                      ),
                    ],
                  ),
                ),

                Expanded(child: _buildAddressContent(context, addressesState)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddressLoadFailure extends StatelessWidget {
  const _AddressLoadFailure({required this.onRetry, this.compact = false});

  final VoidCallback onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: context.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 20,
              color: context.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'تعذر تحميل العناوين. أعد المحاولة.',
                style: AppTextTheme.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.foreground,
                ),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 52,
              color: context.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'تعذر تحميل عناوين التوصيل',
              textAlign: TextAlign.center,
              style: AppTextTheme.cairo(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: context.foreground,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'لم نتمكن من جلب العناوين حالياً. يرجى المحاولة مرة أخرى.',
              textAlign: TextAlign.center,
              style: AppTextTheme.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.mutedForeground,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _TopCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: context.border,
              width: 1,
            ),
          ),
          child: Icon(
            icon,
            size: 20,
            color: context.foreground,
          ),
        ),
      ),
    );
  }
}
