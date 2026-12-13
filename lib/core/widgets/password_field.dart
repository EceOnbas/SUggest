import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_text_field.dart';

/// A password input. With [showToggle] it has an eye button inside the
/// box that shows or hides the password (Log in); without it, it is a plain hidden field
/// (Create account).
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    this.controller,
    this.focusNode,
    this.label = 'Password',
    this.showToggle = true,
    this.isNewPassword = false,
    this.errorText,
    this.errorOutline = false,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction = TextInputAction.done,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String label;
  final bool showToggle;

  /// True on Create account, so the phone offers to save a new password
  /// instead of filling in an old one.
  final bool isNewPassword;
  final String? errorText;

  /// Red outline with no message; see [AppTextField.errorOutline].
  final bool errorOutline;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction textInputAction;
  final bool enabled;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: widget.label,
      controller: widget.controller,
      focusNode: widget.focusNode,
      obscureText: !_shown,
      enabled: widget.enabled,
      errorText: widget.errorText,
      errorOutline: widget.errorOutline,
      autocorrect: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: widget.textInputAction,
      autofillHints: [
        widget.isNewPassword
            ? AutofillHints.newPassword
            : AutofillHints.password,
      ],
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      // Less space on the right, so the eye sits near the edge like the
      // ending of the SU email field.
      boxPadding: widget.showToggle
          ? const EdgeInsets.only(left: 18, right: 6)
          : const EdgeInsets.symmetric(horizontal: 18),
      suffix: widget.showToggle
          ? IconButton(
              // The eye shows what a tap does: an open eye reveals the
              // password, a crossed-out eye hides it again.
              tooltip: _shown ? 'Hide password' : 'Show password',
              isSelected: _shown,
              onPressed: () => setState(() => _shown = !_shown),
              icon: const Icon(
                Icons.visibility_outlined,
                color: AppColors.inputBorder,
              ),
              selectedIcon: const Icon(
                Icons.visibility_off_outlined,
                color: AppColors.inputBorder,
              ),
            )
          : null,
    );
  }
}
