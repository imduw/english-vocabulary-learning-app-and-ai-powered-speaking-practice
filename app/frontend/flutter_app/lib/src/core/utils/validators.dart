/// Shared form validators for Auth and Vocabulary forms.
abstract final class AppValidators {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return 'Vui lòng nhập email.';
    if (!_emailRegex.hasMatch(trimmed)) return 'Email không hợp lệ.';
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Vui lòng nhập mật khẩu.';
    if (text.length < 6) return 'Mật khẩu phải có ít nhất 6 ký tự.';
    return null;
  }

  static String? requiredField(String? value, String fieldName) {
    if ((value ?? '').trim().isEmpty) {
      return '$fieldName không được để trống.';
    }
    return null;
  }
}

