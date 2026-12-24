import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/di/core_providers.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/customer_model.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/edit_profile/editable_avatar_badge.dart';

/// شاشة تعديل الملف الشخصي الفاخرة للعميل (Edit Profile Screen) بتقنية Riverpod
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _emailCtrl;

  String _phoneDisplay = '';
  String? _selectedGender;
  DateTime? _dateOfBirth;
  String _avatarPath = '';
  String _avatarUrl = '';
  bool _isUploadingAvatar = false;
  bool _isSaving = false;
  bool _isSuccess = false;

  final ImagePicker _picker = ImagePicker();

  static String? _normalizeGender(String? raw) {
    final value = raw?.trim().toLowerCase();
    return switch (value) {
      'male' || 'ذكر' => 'male',
      'female' || 'أنثى' => 'female',
      _ => null,
    };
  }

  String? get _formattedDateOfBirth {
    final dob = _dateOfBirth;
    if (dob == null) return null;
    final y = dob.year.toString().padLeft(4, '0');
    final m = dob.month.toString().padLeft(2, '0');
    final d = dob.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  @override
  void initState() {
    super.initState();
    final customer = ref.read(currentCustomerProvider);
    var initialFirst = customer?.firstName?.trim() ?? '';
    var initialLast = customer?.lastName?.trim() ?? '';
    if (initialFirst.isEmpty &&
        (customer?.fullName?.trim().isNotEmpty == true)) {
      final parts = customer!.fullName!.trim().split(RegExp(r'\s+'));
      initialFirst = parts.first;
      if (initialLast.isEmpty && parts.length > 1) {
        initialLast = parts.sublist(1).join(' ');
      }
    }
    final initialEmail = customer?.email ?? '';
    final initialMobile = (customer?.phone ?? customer?.mobile ?? '').trim();

    _firstNameCtrl = TextEditingController(text: initialFirst);
    _lastNameCtrl = TextEditingController(text: initialLast);
    _emailCtrl = TextEditingController(text: initialEmail);
    _phoneDisplay = initialMobile;
    _avatarUrl = customer?.avatarUrl ?? '';
    _selectedGender = _normalizeGender(customer?.gender);
    final rawDob = customer?.dateOfBirth?.trim();
    if (rawDob != null && rawDob.isNotEmpty) {
      _dateOfBirth = DateTime.tryParse(rawDob);
    }
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  bool get _isBusy => _isUploadingAvatar || _isSaving || _isSuccess;

  Future<void> _pickAvatar(ImageSource source) async {
    if (_isBusy) return;
    setState(() => _isUploadingAvatar = true);
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1400,
        imageQuality: 88,
      );
      if (file == null) {
        setState(() => _isUploadingAvatar = false);
        return;
      }

      final directory = await getApplicationDocumentsDirectory();
      final dotIndex = file.path.lastIndexOf('.');
      final ext = dotIndex != -1
          ? file.path.substring(dotIndex).toLowerCase()
          : '.jpg';
      final targetPath =
          '${directory.path}${Platform.pathSeparator}profile_avatar$ext';
      final targetFile = File(targetPath);

      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }

      final copied = await File(file.path).copy(targetPath);
      if (mounted) {
        setState(() {
          _avatarPath = copied.path;
          _avatarUrl = '';
          _isUploadingAvatar = false;
        });
        AppToast.success(
          Tk.profileEditPhotoUpdated.tr,
          title: Tk.commonDone.tr,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        AppToast.error(
          Tk.profileEditPhotoPickFailed.tr,
          title: Tk.commonError.tr,
        );
      }
    }
  }

  Future<void> _pickDateOfBirth() async {
    if (_isBusy) return;
    final now = DateTime.now();
    final maxDate = DateTime(now.year, now.month, now.day - 1);
    final initial = (_dateOfBirth != null && _dateOfBirth!.isBefore(maxDate))
        ? _dateOfBirth!
        : DateTime(now.year - 25, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920, 1, 1),
      lastDate: maxDate,
      helpText: 'اختر تاريخ الميلاد',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
    );
    if (picked != null && mounted) {
      setState(() => _dateOfBirth = picked);
    }
  }

  Future<void> _save() async {
    if (_isBusy) return;

    final firstName = _firstNameCtrl.text.trim();
    final lastName = _lastNameCtrl.text.trim();
    final name = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    final email = _emailCtrl.text.trim();

    if (firstName.isEmpty) {
      AppToast.warning(Tk.profileEditFillAll.tr, title: Tk.commonError.tr);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final session = ref.read(authSessionProvider);
      final isRealAuth =
          session.isAuthenticated && (session.token?.isNotEmpty == true);

      if (isRealAuth) {
        final authRepo = ref.read(authRepositoryProvider);
        final updatedCustomer = await authRepo.updateProfile(
          firstName: firstName,
          lastName: lastName,
          name: name,
          email: email,
          dateOfBirth: _formattedDateOfBirth,
          avatarFilePath: _avatarPath.isNotEmpty ? _avatarPath : null,
        );
        ref.read(authSessionProvider.notifier).setCustomer(updatedCustomer);
      } else {
        ref.read(authSessionProvider.notifier).updateCustomer((current) {
          if (current == null) {
            return CustomerModel(
              id: 1,
              firstName: firstName,
              lastName: lastName.isEmpty ? null : lastName,
              fullName: name,
              email: email,
              mobile: _phoneDisplay.isEmpty ? null : _phoneDisplay,
              gender: _selectedGender,
              dateOfBirth: _formattedDateOfBirth,
            );
          }
          return current.copyWith(
            firstName: firstName,
            lastName: lastName.isEmpty ? current.lastName : lastName,
            fullName: name,
            email: email,
            dateOfBirth: _formattedDateOfBirth ?? current.dateOfBirth,
          );
        });
      }

      if (mounted) {
        HapticFeedback.mediumImpact();
        setState(() {
          _isSaving = false;
          _isSuccess = true;
        });
      }

      await Future<void>.delayed(const Duration(milliseconds: 950));
      if (mounted) {
        AppNav.back();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _isSuccess = false;
        });
        AppNotifier.errorFrom(e);
      }
    }
  }

  Widget _buildReadOnlyPhone(BuildContext context, bool isDark) {
    final hasPhone = _phoneDisplay.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.phone_outlined,
              size: 16,
              color: context.mutedForeground,
            ),
            const SizedBox(width: 6),
            Text(
              Tk.profileEditMobile.tr,
              style: AppTextTheme.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.foreground,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: context.muted.withValues(alpha: isDark ? 0.5 : 0.35),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: context.border,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      hasPhone ? _phoneDisplay : 'غير محدد',
                      style: AppTextTheme.cairo(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: context.mutedForeground,
                      ),
                    ),
                  ),
                ),
              ),
              Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: context.mutedForeground,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyGender(BuildContext context, bool isDark) {
    final label = switch (_selectedGender) {
      'male' => 'ذكر',
      'female' => 'أنثى',
      _ => 'غير محدد',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.wc_rounded, size: 16, color: context.mutedForeground),
            const SizedBox(width: 6),
            Text(
              'الجنس',
              style: AppTextTheme.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.foreground,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: context.muted.withValues(alpha: isDark ? 0.5 : 0.35),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: context.border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                _selectedGender == 'female'
                    ? Icons.female_rounded
                    : Icons.male_rounded,
                size: 18,
                color: context.mutedForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: AppTextTheme.cairo(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: context.mutedForeground,
                  ),
                ),
              ),
              Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: context.mutedForeground,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.background,
      bottomNavigationBar: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final hPad = w > 720 ? (w - 720) / 2 + 16.0 : 16.0;
            return Padding(
              padding: EdgeInsetsDirectional.fromSTEB(hPad, 8, hPad, 14),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                    child: child,
                  ),
                ),
                child: _isSuccess
                    ? Container(
                        key: const ValueKey('save_success_btn'),
                        height: 50,
                        decoration: BoxDecoration(
                          color: context.success,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.elasticOut,
                              builder: (context, val, child) =>
                                  Transform.scale(scale: val, child: child),
                              child: const Icon(
                                Icons.check_circle_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'تم الحفظ بنجاح',
                              style: AppTextTheme.cairo(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      )
                    : AppButton(
                        key: const ValueKey('save_action_btn'),
                        text: _isSaving
                            ? 'جاري الحفظ...'
                            : Tk.profileEditSaveChanges.tr,
                        icon: Icons.check_circle_outline_rounded,
                        isLoading: _isSaving,
                        height: 50,
                        borderRadius: 15,
                        onPressed: _isBusy ? null : _save,
                      ),
              ),
            );
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                // ترويسة الصفحة مع زر الرجوع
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
                              Tk.profileEditTitle.tr,
                              style: AppTextTheme.cairo(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: context.foreground,
                              ),
                            ),
                            Text(
                              Tk.profileEditSubtitle.tr,
                              style: AppTextTheme.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // محتوى الحقول القابل للتمرير
                Expanded(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      16,
                      6,
                      16,
                      30,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // الصورة الشخصية القابلة للتعديل
                        const SizedBox(height: 10),
                        EditableAvatarBadge(
                          name: '${_firstNameCtrl.text} ${_lastNameCtrl.text}'
                              .trim(),
                          avatarPath: _avatarPath,
                          avatarUrl: _avatarUrl,
                          isUploading: _isUploadingAvatar,
                          onPickImage: _pickAvatar,
                        ),
                        const SizedBox(height: 24),

                        // بطاقة المعلومات الأساسية
                        _FormCard(
                          title: 'البيانات الشخصية',
                          icon: Icons.person_outline_rounded,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: AppInputField(
                                    controller: _firstNameCtrl,
                                    label: 'الاسم الأول',
                                    hint: 'مثال: أحمد',
                                    textInputAction: TextInputAction.next,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: AppInputField(
                                    controller: _lastNameCtrl,
                                    label: 'الاسم الأخير',
                                    hint: 'مثال: محمد',
                                    validator: (_) => null,
                                    textInputAction: TextInputAction.next,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            AppInputField(
                              controller: _emailCtrl,
                              label: Tk.profileEditEmail.tr,
                              hint: Tk.profileEditEmailHint.tr,
                              validator: (_) => null,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                            ),
                            const SizedBox(height: 14),
                            _buildReadOnlyPhone(context, isDark),
                            const SizedBox(height: 14),
                            _DateOfBirthField(
                              value: _formattedDateOfBirth,
                              onTap: _pickDateOfBirth,
                            ),
                            const SizedBox(height: 14),
                            _buildReadOnlyGender(context, isDark),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// بطاقة احتواء وتجميع حقول الإدخال
class _FormCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _FormCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.border,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: context.primary,
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: AppTextTheme.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: context.foreground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _DateOfBirthField extends StatelessWidget {
  final String? value;
  final VoidCallback onTap;

  const _DateOfBirthField({required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasValue = value != null && value!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.cake_outlined, size: 16, color: context.mutedForeground),
            const SizedBox(width: 6),
            Text(
              'تاريخ الميلاد',
              style: AppTextTheme.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.foreground,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: context.muted.withValues(alpha: isDark ? 0.5 : 0.35),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.border,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hasValue ? value! : 'اختر تاريخ الميلاد',
                      style: AppTextTheme.cairo(
                        fontSize: 13.5,
                        fontWeight: hasValue
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: hasValue
                            ? context.foreground
                            : context.mutedForeground,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: context.primary,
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
