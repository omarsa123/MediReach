class MedicationItem {
  const MedicationItem({
    required this.name,
    required this.dosage,
    required this.frequency,
    required this.duration,
  });

  final String name;
  final String dosage;
  final String frequency;
  final String duration;
}

/// الروشتة اللي الدكتور كتبها (قبل ما تتبعت للـ API)
class PrescriptionDraft {
  const PrescriptionDraft({
    required this.medications,
    this.appointmentId,
    this.instructions = '',
  });

  final String? appointmentId;
  final List<MedicationItem> medications;
  final String instructions;

  /// الباك اند (POST /medical/prescriptions) بياخد appointmentId + description نصي بس،
  /// فبنركّب الأدوية والتعليمات في نص واحد.
  String toDescription() {
    final lines = <String>[
      for (var i = 0; i < medications.length; i++)
        '${i + 1}. ${medications[i].name} - ${medications[i].dosage} - '
            '${medications[i].frequency} - ${medications[i].duration}',
      if (instructions.trim().isNotEmpty) '\nInstructions: ${instructions.trim()}',
    ];
    return lines.join('\n');
  }
}
