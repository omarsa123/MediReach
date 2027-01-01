import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

InputDecoration doctorFieldDecoration({
  String? label,
  required String hint,
  IconData? icon,
  Widget? suffix,
}) {
  OutlineInputBorder border([Color c = AppColors.dashBorder]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c),
      );

  return InputDecoration(
    labelText: label,
    hintText: hint,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    floatingLabelStyle: const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      color: AppColors.dashTitle,
    ),
    hintStyle: const TextStyle(fontSize: 13, color: AppColors.dashText),
    prefixIcon:
        icon == null ? null : Icon(icon, size: 20, color: AppColors.dashValue),
    suffixIcon: suffix,
    filled: true,
    fillColor: AppColors.dashStatBg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(),
    enabledBorder: border(),
    focusedBorder: border(AppColors.dashAccent),
    errorBorder: border(AppColors.dashDanger),
    focusedErrorBorder: border(AppColors.dashDanger),
  );
}

/// حقل نص بـ label صغير فوق (زي تصميم الفورم)
class DoctorFormField extends StatelessWidget {
  const DoctorFormField({
    super.key,
    required this.label,
    required this.hint,
    this.controller,
    this.icon,
    this.suffix,
    this.validator,
    this.readOnly = false,
    this.initialValue,
    this.keyboardType,
    this.minLines,
    this.maxLines = 1,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;
  final IconData? icon;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final bool readOnly;
  final String? initialValue;
  final TextInputType? keyboardType;
  final int? minLines;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      initialValue: controller == null ? initialValue : null,
      readOnly: readOnly,
      validator: validator,
      keyboardType: keyboardType,
      minLines: minLines,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 14, color: AppColors.dashTitle),
      decoration: doctorFieldDecoration(
        label: label,
        hint: hint,
        icon: icon,
        suffix: suffix,
      ),
    );
  }
}

/// حقل نص كبير (Instructions / Clinical notes) والعنوان بره فوقه
class DoctorTextArea extends StatelessWidget {
  const DoctorTextArea({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.minLines = 5,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final int minLines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.dashTitle,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          minLines: minLines,
          maxLines: minLines + 4,
          style: const TextStyle(fontSize: 13, color: AppColors.dashTitle),
          decoration: doctorFieldDecoration(hint: hint),
        ),
      ],
    );
  }
}

/// قايمة منسدلة بنفس الشكل (Frequency / Specialty)
class DoctorDropdownField extends StatelessWidget {
  const DoctorDropdownField({
    super.key,
    required this.label,
    required this.hint,
    required this.items,
    required this.value,
    required this.onChanged,
    this.icon,
    this.validator,
  });

  final String label;
  final String hint;
  final List<String> items;
  final String? value;
  final ValueChanged<String?> onChanged;
  final IconData? icon;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      validator: validator,
      onChanged: onChanged,
      icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.dashMuted),
      borderRadius: BorderRadius.circular(8),
      style: const TextStyle(fontSize: 14, color: AppColors.dashTitle),
      hint: Text(hint,
          style: const TextStyle(fontSize: 13, color: AppColors.dashText)),
      decoration: doctorFieldDecoration(label: label, hint: hint, icon: icon),
      items: items
          .map((e) => DropdownMenuItem(value: e, child: Text(e)))
          .toList(),
    );
  }
}
