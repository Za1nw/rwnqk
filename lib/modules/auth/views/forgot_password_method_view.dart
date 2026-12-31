import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/localization/app_localizations.dart';
import 'package:rwnaqk_frontend/core/routing/app_nav.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/translations/app_locale_keys.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/modules/auth/providers/auth_flow_providers.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_actions.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_header.dart';
import 'package:rwnaqk_frontend/modules/auth/widgets/auth_scaffold.dart';

class ForgotPasswordMethodScreen extends ConsumerWidget {
  const ForgotPasswordMethodScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(forgotPasswordFlowProvider);
    final notifier = ref.read(forgotPasswordFlowProvider.notifier);

    return AuthScaffold(
      topBar: const AuthLogoBar(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(
            title: Tk.fpTitle.tr,
            subtitle: Tk.fpSubtitle.tr,
          ),
          const SizedBox(height: 22),
          AuthFormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppInputField(
                  controller: notifier.phoneController,
                  label: Tk.registerPhoneLabel.tr,
                  hint: Tk.registerPhoneHint.tr,
                  prefixIcon: Icons.phone_android_rounded,
                  prefixText: '+967 ',
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  validator: AppValidators.yemenPhone,
                ),
                const SizedBox(height: 16),
                AuthPrimaryButton(
                  text: state.isLoading ? '...' : Tk.fpNext.tr,
                  icon: Icons.arrow_forward_rounded,
                  isLoading: state.isLoading,
                  onPressed: state.isLoading ? null : notifier.sendCode,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => AppNav.back(),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
          ),
        ],
      ),
    );
  }
}
