import 'package:flutter/material.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import '../theme/patient_ui_theme.dart';

class ProviderTypeChips extends StatelessWidget {
  const ProviderTypeChips({
    super.key,
    required this.selected,
    required this.onSelected,
    this.showAll = true,
    this.availableTypes,
  });

  final ProviderType selected;
  final ValueChanged<ProviderType> onSelected;
  final bool showAll;
  final List<ProviderType>? availableTypes;

  @override
  Widget build(BuildContext context) {
    final source = availableTypes ?? ProviderType.values;
    final types = source
        .where((type) => showAll || type != ProviderType.all)
        .toList();

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: types.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final type = types[index];
          final isSelected = type == selected;
          return ChoiceChip(
            label: Text(type.label),
            selected: isSelected,
            onSelected: (_) => onSelected(type),
            showCheckmark: false,
            labelStyle: TextStyle(
              color: isSelected ? Colors.white : PatientUiTheme.text,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            backgroundColor: Colors.white,
            selectedColor: PatientUiTheme.primary,
            side: BorderSide(
              color: isSelected ? PatientUiTheme.primary : PatientUiTheme.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
          );
        },
      ),
    );
  }
}
