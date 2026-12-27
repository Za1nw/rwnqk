import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/dialogs/app_confirm_dialog.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_centered_container.dart';
import 'package:rwnaqk_frontend/routes/app_route_args.dart';
import 'package:rwnaqk_frontend/routes/app_routes.dart';

/// شاشة التحقق من رمز الـ OTP بتصميم عصري فائق البساطة والفخامة (3+3 Split Pods)
class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({super.key});

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  final GlobalKey<_LuxurySplitOtpGridState> _otpGridKey =
      GlobalKey<_LuxurySplitOtpGridState>();

  Timer? _countdownTimer;
  Timer? _autoSubmitTimer;
  bool _routeArgumentsScheduled = false;
  int _secondsRemaining = 60;
  bool get _canResend => _secondsRemaining <= 0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );

    _animController.forward();
    _startCountdown();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeArgumentsScheduled) return;

    final args = ModalRoute.of(context)?.settings.arguments;
    _routeArgumentsScheduled = true;
    if (args is! Map) return;

    final flowName = (args[AppRouteArgs.otpFlow] ?? '').toString();
    OtpFlow? flow;
    for (final value in OtpFlow.values) {
      if (value.name == flowName) {
        flow = value;
        break;
      }
    }
    final target = (args[AppRouteArgs.target] ?? args['target'] ?? '')
        .toString()
        .trim();
    final challengeId = args[AppRouteArgs.challengeId]?.toString();
    final customerIdValue = args[AppRouteArgs.customerId];
    final customerId = customerIdValue is int
        ? customerIdValue
        : int.tryParse(customerIdValue?.toString() ?? '');
    final selectedFlow = flow;

    // didChangeDependencies runs while Flutter is building the route subtree.
    // Defer provider writes until the frame has finished to avoid Riverpod's
    // "modify a provider while the widget tree was building" exception.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final notifier = ref.read(forgotPasswordFlowProvider.notifier);
      if (selectedFlow != null) notifier.setFlow(selectedFlow);

      if (target.isNotEmpty) {
        notifier.setTarget(target);
      }

      if (challengeId != null && challengeId.isNotEmpty) {
        notifier.setChallenge(challengeId: challengeId, customerId: customerId);
        notifier.setOtp('');
      }
    });
  }

  @override
  void dispose() {
    _autoSubmitTimer?.cancel();
    _countdownTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  int get _configuredCooldownSec =>
      FirebaseRemoteConfigService.instance.current.otpResendCooldownSeconds;

  void _startCountdown([int? seconds]) {
    final targetSeconds = seconds ?? _configuredCooldownSec;
    _countdownTimer?.cancel();
    setState(() {
      _secondsRemaining = targetSeconds;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining <= 1) {
        timer.cancel();
        if (mounted) {
          setState(() {
            _secondsRemaining = 0;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _secondsRemaining--;
          });
        }
      }
    });
  }

  Future<void> _handleResend() async {
    if (!_canResend || ref.read(forgotPasswordFlowProvider).isLoading) return;
    HapticFeedback.lightImpact();
    final sent = await ref
        .read(forgotPasswordFlowProvider.notifier)
        .resendCode();
    if (!mounted || !sent) return;

    _otpGridKey.currentState?.clear();
    _startCountdown(_configuredCooldownSec);
  }

  void _handleAutoSubmit(String code) {
    final state = ref.read(forgotPasswordFlowProvider);
    if (!state.isLoading && code.length == 6) {
      _autoSubmitTimer?.cancel();
      _autoSubmitTimer = Timer(const Duration(milliseconds: 250), () {
        if (mounted) {
          ref.read(forgotPasswordFlowProvider.notifier).verifyOtp(code);
        }
      });
    }
  }

  void _handleEditTarget(bool isPhoneVerification) {
    if (isPhoneVerification) {
      AppNav.offAllNamed(
        AppRoutes.register,
        arguments: const <String, dynamic>{'focusPhone': true},
      );
      return;
    }
    if (Navigator.of(context).canPop()) {
      AppNav.back();
    } else {
      AppNav.offAllNamed(AppRoutes.forgot);
    }
  }

  Future<void> _handleCancel(bool isPhoneVerification) async {
    final confirmed = await AppConfirmDialog.show(
      title: 'تأكيد الإلغاء',
      message: isPhoneVerification
          ? 'هل أنت متأكد من إلغاء تأكيد رقم الهاتف والعودة إلى شاشة تسجيل الدخول؟'
          : 'هل أنت متأكد من إلغاء عملية التحقق والعودة إلى شاشة تسجيل الدخول؟',
      confirmLabel: 'نعم، إلغاء',
      cancelLabel: 'تراجع',
      isDestructive: true,
    );
    if (confirmed == true && mounted) {
      AppNav.offAllNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(forgotPasswordFlowProvider);
    final notifier = ref.read(forgotPasswordFlowProvider.notifier);
    final isPhoneVerification = state.flow == OtpFlow.phoneVerification;
    final isDark = context.isDark;

    final targetDisplay = state.target.isNotEmpty
        ? state.target
        : '+967 77X XXX XXX';

    return Scaffold(
      backgroundColor: context.background,
      body: AuthBlobBackground(
        child: SafeArea(
          child: AuthCenteredContainer(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 1. أيقونة القفل الملكية المضيئة
                    _buildHeroIcon(context, isDark),
                    const SizedBox(height: 20),

                    // 2. العنوان الرئيسي والوصف الإرشادي
                    Text(
                      isPhoneVerification
                          ? 'تأكيد رقم الهاتف'
                          : Tk.fpVerifyTitle.tr,
                      textAlign: TextAlign.center,
                      style: AppTextTheme.cairo(
                        color: context.foreground,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isPhoneVerification
                          ? 'أدخل الرمز المكوّن من 6 أرقام الذي أرسلناه إلى هاتفك.'
                          : 'أدخل رمز التأكيد المرسل لإعادة تعيين كلمة المرور.',
                      textAlign: TextAlign.center,
                      style: AppTextTheme.cairo(
                        color: context.mutedForeground,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 3. كبسولة الوجهة المدمجة مع زر التعديل (بدون بطاقات ثقيلة)
                    _buildRecipientCapsule(
                      context,
                      targetDisplay,
                      isDark,
                      isPhoneVerification,
                    ),
                    const SizedBox(height: 34),

                    // 4. خانات الإدخال العصرية بتقسيم 3+3 وانسيابية تامة
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: _LuxurySplitOtpGrid(
                        key: _otpGridKey,
                        enabled: !state.isLoading,
                        onChanged: notifier.setOtp,
                        onCompleted: _handleAutoSubmit,
                      ),
                    ),
                    const SizedBox(height: 28),

                    // 5. قسم إعادة الإرسال المدمج
                    _buildResendRow(context, state.isLoading),
                    const SizedBox(height: 26),

                    // 6. الزر الملكي الأساسي لتأكيد الرمز
                    AppButton(
                      text: Tk.fpNext.tr,
                      icon: Icons.arrow_forward_rounded,
                      isLoading: state.isLoading,
                      height: 52,
                      borderRadius: 16,
                      onPressed: state.isLoading || state.otp.length != 6
                          ? null
                          : () => notifier.verifyOtp(state.otp),
                    ),
                    const SizedBox(height: 12),

                    // 7. زر الإلغاء والعودة
                    TextButton(
                      onPressed: () => _handleCancel(isPhoneVerification),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      child: Text(
                        Tk.fpCancel.tr,
                        style: AppTextTheme.cairo(
                          color: context.mutedForeground,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// أيقونة رأسية هادئة تعبر عن الأمان بلمسة ملكية ناعمة
  Widget _buildHeroIcon(BuildContext context, bool isDark) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.card,
        border: Border.all(color: context.border, width: 1.0),
      ),
      child: Center(
        child: Icon(
          Icons.lock_outline_rounded,
          size: 32,
          color: context.primary,
        ),
      ),
    );
  }

  /// كبسولة عرض الوجهة الأنيقة المدمجة
  Widget _buildRecipientCapsule(
    BuildContext context,
    String target,
    bool isDark,
    bool isPhoneVerification,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: context.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.phone_android_rounded, size: 14, color: context.primary),
          const SizedBox(width: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              target,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextTheme.cairo(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: context.foreground,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 1,
            height: 12,
            color: context.mutedForeground.withValues(alpha: 0.35),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => _handleEditTarget(isPhoneVerification),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'تعديل',
                    style: AppTextTheme.cairo(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: context.primary,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(Icons.edit_outlined, size: 12, color: context.primary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// قسم إعادة الإرسال المدمج
  Widget _buildResendRow(BuildContext context, bool isLoading) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'لم يصلك الرمز؟ ',
          style: AppTextTheme.cairo(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: context.mutedForeground,
          ),
        ),
        if (isLoading)
          Text(
            'جارٍ طلب إعادة الإرسال…',
            style: AppTextTheme.cairo(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: context.primary.withValues(alpha: 0.85),
            ),
          )
        else if (_secondsRemaining > 0)
          Text(
            'إعادة الإرسال بعد ${_secondsRemaining.toString().padLeft(2, '0')} ثانية',
            style: AppTextTheme.cairo(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: context.primary.withValues(alpha: 0.85),
            ),
          )
        else
          InkWell(
            onTap: isLoading ? null : _handleResend,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                'إعادة الإرسال الآن',
                style:
                    AppTextTheme.cairo(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: context.primary,
                    ).copyWith(
                      decoration: TextDecoration.underline,
                      decorationColor: context.primary,
                    ),
              ),
            ),
          ),
      ],
    );
  }
}

/// شبكة مربعات الـ OTP العصرية المنقسمة (3 + 3) مع نقطة المؤشر وانتقال فوري
class _LuxurySplitOtpGrid extends StatefulWidget {
  const _LuxurySplitOtpGrid({
    super.key,
    required this.onChanged,
    this.onCompleted,
    this.enabled = true,
  });

  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;
  final bool enabled;

  @override
  State<_LuxurySplitOtpGrid> createState() => _LuxurySplitOtpGridState();
}

class _LuxurySplitOtpGridState extends State<_LuxurySplitOtpGrid>
    with SingleTickerProviderStateMixin {
  static const int _cellCount = 6;
  static const String _arabicIndicDigits = '٠١٢٣٤٥٦٧٨٩';
  static const String _easternArabicDigits = '۰۱۲۳۴۵۶۷۸۹';

  final List<TextEditingController> _controllers = List.generate(
    _cellCount,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = [];
  final List<int> _pulseTicks = List.filled(_cellCount, 0);

  late final AnimationController _cursorAnimController;
  late final Animation<double> _cursorFade;

  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();

    _cursorAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);

    _cursorFade = CurvedAnimation(
      parent: _cursorAnimController,
      curve: Curves.easeInOut,
    );

    for (var i = 0; i < _cellCount; i++) {
      final index = i;
      final node = FocusNode(
        debugLabel: 'SplitOtpBox_$index',
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace) {
            if (_controllers[index].text.isEmpty && index > 0) {
              _isSyncing = true;
              _controllers[index - 1].text = '';
              _isSyncing = false;
              _focusNodes[index - 1].requestFocus();
              _emit();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
      );

      node.addListener(_handleFocusChanged);
      _focusNodes.add(node);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled && _focusNodes.isNotEmpty) {
        _focusNodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _cursorAnimController.dispose();
    for (final node in _focusNodes) {
      node.removeListener(_handleFocusChanged);
      node.dispose();
    }
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void clear() {
    _isSyncing = true;
    for (final c in _controllers) {
      c.clear();
    }
    _isSyncing = false;
    setState(() {});
    _emit();
    if (_focusNodes.isNotEmpty) {
      _focusNodes[0].requestFocus();
    }
  }

  String _normalizeDigits(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      final character = String.fromCharCode(rune);
      final arabicIndex = _arabicIndicDigits.indexOf(character);
      if (arabicIndex != -1) {
        buffer.write(arabicIndex);
        continue;
      }
      final easternIndex = _easternArabicDigits.indexOf(character);
      if (easternIndex != -1) {
        buffer.write(easternIndex);
        continue;
      }
      if (RegExp(r'[0-9]').hasMatch(character)) {
        buffer.write(character);
      }
    }
    return buffer.toString();
  }

  void _emit() {
    final code = _controllers.map((c) => c.text).join();
    widget.onChanged(code);
    if (code.length == _cellCount) {
      widget.onCompleted?.call(code);
    }
  }

  int _firstEmptyIndex() {
    for (var i = 0; i < _cellCount; i++) {
      if (_controllers[i].text.isEmpty) {
        return i;
      }
    }
    return _cellCount - 1;
  }

  void _pasteCode(String digits, {int startIndex = 0}) {
    if (digits.isEmpty) return;
    _isSyncing = true;
    for (var i = 0; i < _cellCount; i++) {
      if (i >= startIndex && (i - startIndex) < digits.length) {
        _controllers[i].text = digits[i - startIndex];
        _pulseTicks[i]++;
      }
    }
    _isSyncing = false;
    setState(() {});
    _emit();

    final nextIndex = (startIndex + digits.length).clamp(0, _cellCount - 1);
    if (digits.length >= _cellCount) {
      FocusScope.of(context).unfocus();
      HapticFeedback.mediumImpact();
    } else {
      _focusNodes[nextIndex].requestFocus();
      HapticFeedback.lightImpact();
    }
  }

  void _handleChanged(int index, String value) {
    if (_isSyncing) return;

    final normalized = _normalizeDigits(value);

    // حالة اللصق المباشر
    if (normalized.length > 1) {
      _pasteCode(normalized, startIndex: index);
      return;
    }

    if (normalized.isNotEmpty) {
      final singleChar = normalized[normalized.length - 1];
      _isSyncing = true;
      _controllers[index].text = singleChar;
      _controllers[index].selection = const TextSelection.collapsed(offset: 1);
      _isSyncing = false;

      setState(() {
        _pulseTicks[index]++;
      });
      HapticFeedback.lightImpact();

      // الانتقال الفوري التلقائي للخانة التالية
      if (index < _cellCount - 1) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
        HapticFeedback.mediumImpact();
      }
    } else {
      _isSyncing = true;
      _controllers[index].text = '';
      _isSyncing = false;
    }

    _emit();
  }

  Widget _buildBox(int index, double boxWidth, double boxHeight) {
    final isFocused = _focusNodes[index].hasFocus;
    final hasValue = _controllers[index].text.isNotEmpty;

    final Color borderColor = isFocused
        ? context.primary
        : (hasValue ? context.primary.withValues(alpha: 0.5) : context.border);

    final Color bgColor = context.card;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: boxWidth,
      height: boxHeight,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: isFocused ? 1.8 : 1.0),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // نقطة دلالية ناعمة جداً في الخانات الفارغة غير المحددة
          if (!isFocused && !hasValue)
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.mutedForeground.withValues(alpha: 0.35),
              ),
            ),

          // مؤشر الكتابة الوامض الأنيق عندما تكون الخانة محددة وفارغة
          if (isFocused && !hasValue)
            FadeTransition(
              opacity: _cursorFade,
              child: Container(
                width: 2.2,
                height: boxHeight * 0.44,
                decoration: BoxDecoration(
                  color: context.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

          // انميشن الارتداد للرقم المكتوب
          TweenAnimationBuilder<double>(
            key: ValueKey(_pulseTicks[index]),
            tween: Tween<double>(begin: 0.72, end: 1.0),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) {
              return Transform.scale(
                scale: hasValue ? scale : 1.0,
                child: TextField(
                  controller: _controllers[index],
                  focusNode: _focusNodes[index],
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  maxLines: 1,
                  showCursor: false,
                  style: AppTextTheme.cairo(
                    color: context.foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: boxHeight * 0.44,
                    height: 1.1,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹]')),
                  ],
                  decoration: const InputDecoration(
                    counterText: '',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (val) => _handleChanged(index, val),
                  onTap: () {
                    final target = _firstEmptyIndex();
                    if (target < index) {
                      _focusNodes[target].requestFocus();
                    }
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// الفاصل البصري الأنيق بين أول 3 أرقام وآخر 3 أرقام
  Widget _buildMiddleDivider(BuildContext context) {
    return Container(
      width: 10,
      height: 2.5,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: context.mutedForeground.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        // حساب الفواصل لتوزيع 3+3 بتوازن هندسي مريح
        final gap = availableWidth < 350 ? 5.0 : 7.0;
        const middleExtra = 10.0;
        final totalGaps = (4 * gap) + middleExtra;
        final boxWidth = ((availableWidth - totalGaps) / _cellCount).clamp(
          38.0,
          48.0,
        );
        final boxHeight = (boxWidth * 1.25).clamp(48.0, 60.0);

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            // المجموعة الأولى (3 أرقام)
            _buildBox(0, boxWidth, boxHeight),
            SizedBox(width: gap),
            _buildBox(1, boxWidth, boxHeight),
            SizedBox(width: gap),
            _buildBox(2, boxWidth, boxHeight),

            // الفاصل الأوسط (Dash)
            _buildMiddleDivider(context),

            // المجموعة الثانية (3 أرقام)
            _buildBox(3, boxWidth, boxHeight),
            SizedBox(width: gap),
            _buildBox(4, boxWidth, boxHeight),
            SizedBox(width: gap),
            _buildBox(5, boxWidth, boxHeight),
          ],
        );
      },
    );
  }
}
