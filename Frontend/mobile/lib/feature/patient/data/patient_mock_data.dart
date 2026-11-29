import 'package:flutter/material.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';

/// Static UI labels for the three appointment delivery modes.
/// Provider records, services, schedules and appointments are loaded from the API.
class PatientMockData {
  PatientMockData._();

  static const services = <HomeService>[
    HomeService(
      id: 'home_visit',
      title: 'Home Visit',
      description: 'Care at your doorstep',
      icon: Icons.home_outlined,
      providerTypes: [
        ProviderType.doctor,
        ProviderType.nurse,
        ProviderType.physiotherapist,
        ProviderType.labTechnician,
      ],
    ),
    HomeService(
      id: 'online_consultation',
      title: 'Online Consultation',
      description: 'Video call with a doctor',
      icon: Icons.video_call_outlined,
      providerTypes: [ProviderType.doctor],
    ),
    HomeService(
      id: 'clinic_appointment',
      title: 'In-person Appointment',
      description: 'Visit a provider location',
      icon: Icons.local_hospital_outlined,
      providerTypes: [
        ProviderType.doctor,
        ProviderType.nurse,
        ProviderType.physiotherapist,
        ProviderType.labTechnician,
      ],
    ),
  ];
}
