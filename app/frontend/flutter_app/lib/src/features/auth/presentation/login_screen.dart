import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../application/auth_controller.dart';

/// 03 · Login Screen
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final emailErr = AppValidators.email(_emailController.text);
    final passErr = AppValidators.loginPassword(_passwordController.text);
    setState(() {
      _emailError = emailErr;
      _passwordError = passErr;
    });
    if (emailErr != null || passErr != null) return;

    final ok = await ref
        .read(authControllerProvider.notifier)
        .login(
          email: _emailController.text,
          password: _passwordController.text,
        );
    if (ok && mounted) {
      context.go(AppRoutes.home);
    }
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
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: AppTypography.brandSplash.copyWith(
                      fontSize: 48,
                      color: AppColors.of(context).ink,
                    ),
                    children: [
                      const TextSpan(text: 'Lex'),
                      TextSpan(
                        text: 'i',
                        style: AppTypography.brandSplash.copyWith(fontSize: 48),
                      ),
                      TextSpan(
                        text: '.',
                        style: TextStyle(color: AppColors.of(context).primary),
                      ),
                    ],
                  ),
                ),
              ),
              LexiCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LexiTextField(
                      label: 'Email',
                      controller: _emailController,
                      hintText: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      errorText: _emailError,
                      prefixIcon: Icons.email_outlined,
                      onChanged: (_) {
                        if (_emailError != null) {
                          setState(() => _emailError = null);
                        }
                      },
                    ),
                    LexiTextField(
                      label: 'Password',
                      controller: _passwordController,
                      hintText: '••••••••',
                      obscureText: true,
                      errorText: _passwordError,
                      prefixIcon: Icons.lock_outline_rounded,
                      onChanged: (_) {
                        if (_passwordError != null) {
                          setState(() => _passwordError = null);
                        }
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => context.push(AppRoutes.forgotPassword),
                        child: Text(
                          'Quên mật khẩu?',
                          style: AppTypography.link,
                        ),
                      ),
                    ),
                    if (auth.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).redSoft,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(
                            color: AppColors.of(context).red
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: AppColors.of(context).red,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                auth.errorMessage!,
                                style: AppTypography.note.copyWith(
                                  color: AppColors.of(context).red,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    LexiButton(
                      label: 'Đăng nhập',
                      fullWidth: true,
                      isLoading: auth.isLoading,
                      onPressed: _submit,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        'hoặc',
                        textAlign: TextAlign.center,
                        style: AppTypography.note.copyWith(
                          color: AppColors.of(context).tabInactive,
                        ),
                      ),
                    ),
                    LexiButton(
                      label: 'Tạo tài khoản',
                      variant: LexiButtonVariant.outline,
                      fullWidth: true,
                      onPressed: () => context.push(AppRoutes.register),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Nếu bạn không muốn tạo tài khoản của Lexi',
                style: AppTypography.note,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              LexiButton(
                label: 'Tiếp tục không cần tài khoản',
                variant: LexiButtonVariant.soft,
                fullWidth: true,
                onPressed: () async {
                  await ref
                      .read(authControllerProvider.notifier)
                      .continueAsGuest();
                  if (context.mounted) context.go(AppRoutes.home);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
