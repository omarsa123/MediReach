import '../models/patient_ui_models.dart';

/// Rating metadata is currently absent from the patient discovery responses.
/// This helper exposes only values actually returned by the API.
class PatientReviewStore {
  PatientReviewStore._();

  static bool canReview(PatientAppointment appointment) =>
      appointment.status.toLowerCase() == 'completed' &&
      appointment.review == null;

  static double averageRating(HealthcareProvider provider) => provider.rating;

  static int reviewCount(HealthcareProvider provider) => provider.reviewCount;
}
