import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../application/auth_controller.dart';

/// 03b · Forgot Password Screen
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  String? _emailError;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final err = AppValidators.email(_emailController.text);
    setState(() => _emailError = err);
    if (err != null) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendPasswordReset(_emailController.text);
    if (!ok || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Nếu email này có tài khoản, hướng dẫn đặt lại mật khẩu sẽ được gửi.',
        ),
      ),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LexiAppBar(
                title: 'Quên mật khẩu',
                subtitle: 'Nhận liên kết đặt lại mật khẩu qua email',
                showBack: true,
                onBack: () => context.pop(),
              ),
              LexiCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LexiTextField(
                      label: 'Email đã đăng ký',
                      controller: _emailController,
                      hintText: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      errorText: _emailError,
                    ),
                    if (auth.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(auth.errorMessage!, style: AppTypography.note),
                    ],
                    const SizedBox(height: 18),
                    LexiButton(
                      label: 'Gửi yêu cầu đặt lại mật khẩu',
                      fullWidth: true,
                      isLoading: auth.isLoading,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
              Text(
                'Kiểm tra hộp thư đến hoặc thư mục spam sau khi gửi yêu cầu.',
                style: AppTypography.note,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
