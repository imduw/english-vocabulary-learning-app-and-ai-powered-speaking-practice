import 'dart:convert';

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

/// 03a · Register Screen
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nameErr = AppValidators.requiredField(
      _nameController.text,
      'Họ và tên',
    );
    final emailErr = AppValidators.email(_emailController.text);
    final passErr =
        AppValidators.password(_passwordController.text) ??
        (_passwordController.text.length < 8
            ? 'Mật khẩu phải có ít nhất 8 ký tự.'
            : utf8.encode(_passwordController.text).length > 72
            ? 'Mật khẩu không được dài quá 72 byte.'
            : null);
    final confirmErr = _confirmController.text != _passwordController.text
        ? 'Mật khẩu xác nhận không khớp.'
        : null;

    setState(() {
      _nameError = nameErr;
      _emailError = emailErr;
      _passwordError = passErr;
      _confirmError = confirmErr;
    });

    if (nameErr != null ||
        emailErr != null ||
        passErr != null ||
        confirmErr != null) {
      return;
    }

    final ok = await ref
        .read(authControllerProvider.notifier)
        .register(
          name: _nameController.text,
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
              LexiAppBar(
                title: 'Tạo tài khoản',
                subtitle: 'Đồng bộ từ vựng và tiến độ học tập',
                showBack: true,
                onBack: () => context.pop(),
              ),
              LexiCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LexiTextField(
                      label: 'Họ và tên',
                      controller: _nameController,
                      hintText: 'Tên của bạn',
                      prefixIcon: Icons.person_outline_rounded,
                      errorText: _nameError,
                    ),
                    LexiTextField(
                      label: 'Email',
                      controller: _emailController,
                      hintText: 'you@example.com',
                      keyboardType: TextInputType.emailAddress,
                      prefixIcon: Icons.email_outlined,
                      errorText: _emailError,
                    ),
                    LexiTextField(
                      label: 'Mật khẩu',
                      controller: _passwordController,
                      hintText: 'Tối thiểu 8 ký tự',
                      obscureText: true,
                      prefixIcon: Icons.lock_outline_rounded,
                      errorText: _passwordError,
                    ),
                    LexiTextField(
                      label: 'Xác nhận mật khẩu',
                      controller: _confirmController,
                      hintText: 'Nhập lại mật khẩu',
                      obscureText: true,
                      prefixIcon: Icons.lock_outline_rounded,
                      errorText: _confirmError,
                    ),
                    const SizedBox(height: 18),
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
                      label: 'Đăng ký tài khoản',
                      fullWidth: true,
                      isLoading: auth.isLoading,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => context.pop(),
                        child: Text(
                          'Đã có tài khoản? Đăng nhập',
                          style: AppTypography.link,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
