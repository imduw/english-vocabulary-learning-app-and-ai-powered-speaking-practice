import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../application/profile_controller.dart';

/// Full-screen Edit Profile (display name & avatar only, with unsaved exit guard)
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _nameController = TextEditingController();
  late Color _selectedBg;
  late Color _selectedFg;
  bool _isDirty = false;
  String? _nameError;

  static const _avatarOptions = [
    (bg: AppColors.primarySoft, fg: AppColors.primary),
    (bg: AppColors.mint, fg: AppColors.green),
    (bg: AppColors.orangeSoft, fg: AppColors.orangeText),
    (bg: AppColors.redSoft, fg: AppColors.red),
  ];

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileControllerProvider);
    _nameController.text = profile.displayName;
    _selectedBg = profile.avatarBg;
    _selectedFg = profile.avatarColor;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleBack() async {
    if (!_isDirty) {
      if (mounted) context.pop();
      return;
    }
    final confirm = await LexiConfirmDialog.show(
      context,
      title: 'Thay đổi chưa được lưu',
      message: 'Bạn có thay đổi hồ sơ chưa lưu. Bạn có chắc muốn thoát không?',
      cancelLabel: 'Ở lại',
      confirmLabel: 'Thoát',
    );
    if (confirm && mounted) context.pop();
  }

  void _save() {
    final err = AppValidators.requiredField(_nameController.text, 'Tên hiển thị');
    setState(() => _nameError = err);
    if (err != null) return;

    ref.read(profileControllerProvider.notifier).updateProfile(
          displayName: _nameController.text,
          avatarBg: _selectedBg,
          avatarColor: _selectedFg,
        );
    _isDirty = false;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã lưu thay đổi hồ sơ!')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = _nameController.text.trim();
    final initial = trimmed.isEmpty ? 'A' : trimmed[0].toUpperCase();

    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LexiAppBar(
                  title: 'Chỉnh sửa hồ sơ',
                  subtitle: 'Cập nhật tên hiển thị và ảnh đại diện',
                  showBack: true,
                  onBack: _handleBack,
                ),
                LexiCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 37,
                        backgroundColor: _selectedBg,
                        child: Text(
                          initial,
                          style: AppTypography.screenTitle.copyWith(
                            color: _selectedFg,
                            fontSize: 28,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Chọn màu ảnh đại diện',
                        style: AppTypography.kicker,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: _avatarOptions.map((opt) {
                          final active = opt.bg == _selectedBg;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: GestureDetector(
                              onTap: () => setState(() {
                                _selectedBg = opt.bg;
                                _selectedFg = opt.fg;
                                _isDirty = true;
                              }),
                              child: Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: opt.bg,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: active
                                        ? AppColors.primary
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  initial,
                                  style: AppTypography.sectionTitle.copyWith(
                                    color: opt.fg,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                LexiTextField(
                  label: 'TÊN HIỂN THỊ',
                  controller: _nameController,
                  errorText: _nameError,
                  onChanged: (_) => setState(() {
                    _isDirty = true;
                    _nameError = null;
                  }),
                ),
                const SizedBox(height: 18),
                LexiButton(
                  label: 'Lưu thay đổi',
                  fullWidth: true,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

