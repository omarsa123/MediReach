class MedicalReportDraft {
  const MedicalReportDraft({
    required this.title,
    required this.diagnosis,
    this.appointmentId,
    this.symptoms = '',
    this.notes = '',
  });

  final String? appointmentId;
  final String title;
  final String diagnosis;
  final String symptoms;
  final String notes;

  /// الباك اند (POST /medical/notes) بياخد appointmentId + content نصي،
  /// وبيعمل upsert (يعني التقرير الجديد بيكتب فوق القديم لنفس الموعد).
  String toContent() {
    return [
      'Title: $title',
      'Diagnosis: $diagnosis',
      if (symptoms.trim().isNotEmpty) 'Symptoms: ${symptoms.trim()}',
      if (notes.trim().isNotEmpty) 'Clinical notes: ${notes.trim()}',
    ].join('\n');
  }
}
