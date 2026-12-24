import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_blob_background.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_centered_container.dart';

class ForgotPasswordMethodScreen extends ConsumerWidget {
  const ForgotPasswordMethodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(forgotPasswordFlowProvider);
    final notifier = ref.read(forgotPasswordFlowProvider.notifier);

    return Scaffold(
      backgroundColor: context.background,
      body: AuthBlobBackground(
        child: SafeArea(
          child: AuthCenteredContainer(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Avatar
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.card,
                    border: Border.all(
                      color: context.border,
                    ),
                  ),
                  child: Icon(
                    Icons.lock_reset_rounded,
                    color: context.primary,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),

                AuthTitleBlock(
                  title: Tk.fpTitle.tr,
                  subtitle: Tk.fpSubtitle.tr,
                ),
                const SizedBox(height: 18),

                const SizedBox(height: 14),
                AppInputField(
                  controller: notifier.phoneController,
                  label: Tk.registerPhoneLabel.tr,
                  hint: Tk.registerPhoneHint.tr,
                  prefixIcon: Icons.phone_android_rounded,
                  keyboardType: TextInputType.phone,
                  validator: AppValidators.yemenPhone,
                ),

                const SizedBox(height: 20),

                AppButton(
                  text: state.isLoading ? '...' : Tk.fpNext.tr,
                  icon: Icons.arrow_forward_rounded,
                  isLoading: state.isLoading,
                  onPressed: state.isLoading ? null : notifier.sendCode,
                  height: 52,
                ),
                const SizedBox(height: 10),

                TextButton(
                  onPressed: () => AppNav.back(),
                  child: Text(
                    Tk.fpCancel.tr,
                    style: TextStyle(
                      fontFamily: AppTextTheme.fontFamily,
                      color: context.mutedForeground,
                      fontSize: 14,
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
