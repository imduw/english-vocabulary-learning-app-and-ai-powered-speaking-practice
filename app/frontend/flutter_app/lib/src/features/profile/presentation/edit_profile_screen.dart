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
  late String _initialName;
  late Color _initialBg;
  late Color _initialFg;
  bool _isDirty = false;
  bool _initializedAvatarColors = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileControllerProvider);
    _initialName = profile.displayName;
    _nameController.text = _initialName;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedAvatarColors) return;
    final profile = ref.read(profileControllerProvider);
    final colors = AppColors.of(context);
    _initialBg = profile.avatarBg ?? colors.primarySoft;
    _initialFg = profile.avatarColor ?? colors.primary;
    _selectedBg = _initialBg;
    _selectedFg = _initialFg;
    _initializedAvatarColors = true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _updateDirtyState() {
    _isDirty =
        _nameController.text != _initialName ||
        _selectedBg != _initialBg ||
        _selectedFg != _initialFg;
  }

  Future<void> _handleBack() async {
    if (ref.read(profileControllerProvider).isSaving) return;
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

  Future<void> _save() async {
    final err = AppValidators.requiredField(
      _nameController.text,
      'Tên hiển thị',
    );
    final name = _nameController.text.trim();
    final nameError =
        err ?? (name.length > 120 ? 'Tên hiển thị tối đa 120 ký tự.' : null);
    setState(() => _nameError = nameError);
    if (nameError != null) return;

    final saved = await ref
        .read(profileControllerProvider.notifier)
        .updateProfile(
          displayName: _nameController.text,
          avatarBg: _selectedBg,
          avatarColor: _selectedFg,
        );
    if (!mounted || !saved) return;
    _isDirty = false;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Đã lưu thay đổi hồ sơ!')));
    context.pop();
  }

  Future<void> _reloadProfile() async {
    await ref.read(profileControllerProvider.notifier).load();
    if (!mounted) return;
    final profile = ref.read(profileControllerProvider);
    final colors = AppColors.of(context);
    if (profile.errorMessage == null && !profile.isLoading) {
      setState(() {
        _initialName = profile.displayName;
        _initialBg = profile.avatarBg ?? colors.primarySoft;
        _initialFg = profile.avatarColor ?? colors.primary;
        _nameController.text = _initialName;
        _selectedBg = _initialBg;
        _selectedFg = _initialFg;
        _isDirty = false;
        _nameError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileControllerProvider);
    final colors = AppColors.of(context);
    final avatarOptions = [
      (bg: colors.primarySoft, fg: colors.primary),
      (bg: colors.mint, fg: colors.green),
      (bg: colors.orangeSoft, fg: colors.orangeText),
      (bg: colors.redSoft, fg: colors.red),
    ];
    final trimmed = _nameController.text.trim();
    final initial = trimmed.isEmpty ? 'A' : trimmed[0].toUpperCase();

    return PopScope(
      canPop: !_isDirty && !profile.isSaving,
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
                        children: avatarOptions.map((opt) {
                          final active = opt.bg == _selectedBg;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Semantics(
                              button: true,
                              selected: active,
                              label: 'Màu ảnh đại diện',
                              child: Material(
                                color: Colors.transparent,
                                shape: const CircleBorder(),
                                child: InkWell(
                                  onTap: profile.isSaving
                                      ? null
                                      : () => setState(() {
                                          _selectedBg = opt.bg;
                                          _selectedFg = opt.fg;
                                          _updateDirtyState();
                                        }),
                                  customBorder: const CircleBorder(),
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: opt.bg,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: active
                                            ? AppColors.of(context).primary
                                            : Colors.transparent,
                                        width: 2,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: active
                                        ? Icon(
                                            Icons.check_rounded,
                                            color: opt.fg,
                                            size: 20,
                                          )
                                        : Text(
                                            initial,
                                            style: AppTypography.sectionTitle
                                                .copyWith(color: opt.fg),
                                          ),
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
                  enabled: !profile.isSaving,
                  onChanged: (_) => setState(() {
                    _updateDirtyState();
                    _nameError = null;
                  }),
                ),
                if (profile.errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    profile.errorMessage!,
                    style: AppTypography.kicker.copyWith(
                      color: AppColors.of(context).red,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: profile.isLoading || profile.isSaving
                        ? null
                        : _reloadProfile,
                    child: const Text('Tải lại hồ sơ'),
                  ),
                ],
                const SizedBox(height: 18),
                LexiButton(
                  label: 'Lưu thay đổi',
                  fullWidth: true,
                  onPressed: _save,
                  isLoading: profile.isSaving,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
