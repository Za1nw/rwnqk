import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rwnaqk_frontend/core/services/auth/providers/auth_session_providers.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_providers.dart';
import 'package:rwnaqk_frontend/core/utils/app_notifier.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/account_deletion_providers.dart';

class AccountDeletionScreen extends ConsumerStatefulWidget {
  const AccountDeletionScreen({super.key});

  @override
  ConsumerState<AccountDeletionScreen> createState() =>
      _AccountDeletionScreenState();
}

class _AccountDeletionScreenState extends ConsumerState<AccountDeletionScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final customer = ref.read(currentCustomerProvider);
      if (customer?.phone != null && customer!.phone!.isNotEmpty) {
        _phoneController.text = customer.phone!;
      }
      ref.read(accountDeletionProvider.notifier).loadExistingStatus();
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _openWebDeletionPage() async {
    final rawUrl = ref.read(remoteConfigProvider).accountDeletionWebUrl.trim();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme) {
      AppNotifier.error('رابط صفحة حذف الحساب غير متاح حالياً.');
      return;
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      AppNotifier.error('تعذر فتح صفحة حذف الحساب في المتصفح.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountDeletionProvider);
    final notifier = ref.read(accountDeletionProvider.notifier);
    final customerPhone =
        ref.watch(currentCustomerProvider)?.phone?.trim() ?? '';
    if (_phoneController.text.isEmpty && customerPhone.isNotEmpty) {
      _phoneController.text = customerPhone;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('حذف الحساب')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECDCA)),
                      ),
                      child: Text(
                        state.errorMessage!,
                        style: const TextStyle(color: Color(0xFFB42318)),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (state.step == AccountDeletionStep.intro) ...[
                    const Text(
                      'طلب حذف حسابك وبياناتك الشخصية',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'لحماية حسابك، يجب التحقق من ملكية رقم الهاتف المسجل عبر رمز التحقق (OTP) قبل تأكيد الحذف.',
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phoneController,
                      readOnly: true,
                      enabled: false,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رقم الهاتف المسجل',
                        border: OutlineInputBorder(),
                        suffixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed:
                          state.isLoading ||
                              _phoneController.text.trim().isEmpty
                          ? null
                          : () => notifier.requestOtp(_phoneController.text),
                      child: state.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('إرسال رمز التحقق'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _openWebDeletionPage,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('فتح صفحة حذف الحساب على الويب'),
                    ),
                  ] else if (state.step == AccountDeletionStep.otpVerify) ...[
                    const Text(
                      'أدخل رمز التحقق',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'أدخل الرمز المكون من 6 أرقام المرسل إلى هاتفك.',
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رمز التحقق (OTP)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: state.isLoading
                          ? null
                          : () => notifier.verifyOtp(_otpController.text),
                      child: state.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('تأكيد الرمز'),
                    ),
                    TextButton(
                      onPressed: state.isLoading
                          ? null
                          : () {
                              _otpController.clear();
                              notifier.backToIntro();
                            },
                      child: const Text('إلغاء'),
                    ),
                  ] else if (state.step == AccountDeletionStep.review) ...[
                    const Text(
                      'مراجعة قبل التأكيد النهائي',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '• سيتم تسجيل خروجك من جميع الأجهزة وإيقاف الإشعارات التلقائية فوراً، وجدولة حذف حسابك وبياناتك الشخصية نهائياً بعد 30 يوماً (الاسم، رقم الهاتف، البريد الإلكتروني، الصورة، العناوين غير المرتبطة بطلبات، السلة، والمفضلة).\n'
                      '• إذا قمت بتسجيل الدخول مجدداً قبل انتهاء الـ 30 يوماً، سيُلغى طلب الحذف تلقائياً ويعود حسابك نشطاً.\n'
                      '• قد يتم الاحتفاظ بالسجلات التجارية والمحاسبية فقط (أرقام الطلبات، الفواتير، المدفوعات، والمحفظة) بعد إزالة بياناتك الشخصية منها، وذلك لأغراض الامتثال القانوني والمحاسبي.',
                    ),
                    if (!state.canDeleteImmediately &&
                        state.blockingMessages.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFAEB),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFEDF89)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'توجد التزامات نشطة (سيتم تأجيل التنفيذ النهائي):',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            ...state.blockingMessages.map((m) => Text('• $m')),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFB42318),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: state.isLoading
                          ? null
                          : notifier.submitDeletion,
                      child: state.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('تأكيد حذف الحساب'),
                    ),
                  ] else if (state.step == AccountDeletionStep.result) ...[
                    _ResultView(
                      status: state.currentRequest?.status ?? '',
                      messages:
                          state.currentRequest?.blockingMessages ?? const [],
                      scheduledAt: state.currentRequest?.scheduledAt,
                      daysRemaining: state.currentRequest?.daysRemaining,
                      canCancel: state.currentRequest?.canCancel == true,
                      isLoading: state.isLoading,
                      onRefresh: notifier.refreshStatus,
                      onCancel: notifier.cancelDeletion,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultView extends StatelessWidget {
  final String status;
  final List<String> messages;
  final DateTime? scheduledAt;
  final int? daysRemaining;
  final bool canCancel;
  final bool isLoading;
  final VoidCallback onRefresh;
  final VoidCallback onCancel;

  const _ResultView({
    required this.status,
    required this.messages,
    this.scheduledAt,
    this.daysRemaining,
    required this.canCancel,
    required this.isLoading,
    required this.onRefresh,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final isScheduled = status == 'scheduled';
    final isPending = status == 'pending_orders';
    final isCancelled = status == 'cancelled';
    final isCompleted = status == 'completed';

    const statusLabels = {
      'pending_verification': 'بانتظار التحقق',
      'scheduled': 'مجدول للحذف خلال 30 يوماً',
      'pending_orders': 'بانتظار اكتمال الطلبات',
      'ready_for_deletion': 'جاهز للتنفيذ',
      'processing': 'جاري تنفيذ الحذف',
      'completed': 'تم حذف الحساب بنجاح',
      'cancelled': 'تم إلغاء طلب حذف الحساب',
      'failed': 'تعذر تنفيذ الحذف',
    };

    final title = isCompleted
        ? 'تم حذف الحساب نهائياً بنجاح'
        : isScheduled
        ? 'تم جدولة حذف حسابك بعد 30 يوماً'
        : isPending
        ? 'طلب الحذف بانتظار اكتمال الطلبات'
        : isCancelled
        ? 'تم إلغاء طلب حذف الحساب'
        : 'حالة طلب الحذف: ${statusLabels[status] ?? status}';

    final localScheduled = scheduledAt?.toLocal();
    final dateText = localScheduled != null
        ? '${localScheduled.year}-${localScheduled.month.toString().padLeft(2, '0')}-${localScheduled.day.toString().padLeft(2, '0')}'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        if (isScheduled) ...[
          const SizedBox(height: 10),
          Text(
            dateText != null
                ? 'سيتم حذف حسابك وبياناتك الشخصية نهائياً بتاريخ $dateText'
                      '${daysRemaining != null ? ' (المتبقي: $daysRemaining يوم)' : ''}. '
                      'إذا سجّلت الدخول مجدداً قبل هذا التاريخ سيُلغى طلب الحذف تلقائياً.'
                : 'تم إيقاف حسابك وجدولته للحذف النهائي بعد 30 يوماً. إذا سجّلت الدخول مجدداً قبل انتهاء المدة سيُلغى طلب الحذف تلقائياً.',
          ),
        ],
        const SizedBox(height: 12),
        if (messages.isNotEmpty) ...[
          ...messages.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('• $m'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (isPending || isScheduled) ...[
          OutlinedButton(
            onPressed: isLoading ? null : onRefresh,
            child: const Text('تحديث الحالة'),
          ),
          const SizedBox(height: 10),
        ],
        if (canCancel)
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB42318),
              foregroundColor: Colors.white,
            ),
            onPressed: isLoading ? null : onCancel,
            child: const Text('إلغاء طلب الحذف'),
          ),
      ],
    );
  }
}
