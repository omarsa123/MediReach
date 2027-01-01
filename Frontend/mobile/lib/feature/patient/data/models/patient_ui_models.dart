import 'package:flutter/material.dart';

enum ProviderType {
  all('All'),
  doctor('Doctors'),
  nurse('Nurses'),
  physiotherapist('Physiotherapists'),
  labTechnician('Lab technicians');

  const ProviderType(this.label);
  final String label;
}

class HomeService {
  const HomeService({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.providerTypes,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final List<ProviderType> providerTypes;

  @override
  bool operator ==(Object other) => other is HomeService && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class ProviderSchedule {
  const ProviderSchedule({
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.deliveryMode,
  });

  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final String deliveryMode;
}

class HealthcareProvider {
  const HealthcareProvider({
    required this.id,
    required this.name,
    required this.type,
    required this.specialty,
    required this.organization,
    required this.rating,
    required this.reviewCount,
    required this.price,
    required this.initials,
    this.isVerified = true,
    this.servicePrices = const {},
    this.providerServiceIds = const {},
    this.serviceIds = const {},
    this.serviceDurations = const {},
    this.serviceNames = const {},
    this.serviceDescriptions = const {},
    this.serviceDeliveryModes = const {},
    this.serviceOrganizationNames = const {},
    this.serviceOrganizationTypes = const {},
    this.profilePictureUrl,
    this.experienceYears = 0,
    this.homeVisitCount = 0,
    this.qualification = '',
    this.schedules = const [],
    this.about = '',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.reviews = const [],
  });

  final String id;
  final String name;
  final ProviderType type;
  final String specialty;
  final String organization;
  final double rating;
  final int reviewCount;
  final double price;
  final String initials;
  final bool isVerified;
  final Map<String, double> servicePrices;
  /// Maps the app's service mode IDs to the backend ProviderService IDs.
  final Map<String, int> providerServiceIds;
  /// Maps each displayed offer key to the catalogue Service ID used by availability lookup.
  final Map<String, int> serviceIds;
  final Map<String, int> serviceDurations;
  final Map<String, String> serviceNames;
  final Map<String, String> serviceDescriptions;
  /// Backend delivery mode for each provider service (Online/InPerson/HomeVisit).
  final Map<String, String> serviceDeliveryModes;
  final Map<String, String> serviceOrganizationNames;
  final Map<String, String> serviceOrganizationTypes;
  final String? profilePictureUrl;
  final int experienceYears;
  final int homeVisitCount;
  final String qualification;
  final List<ProviderSchedule> schedules;
  final String about;
  final String address;
  final String phone;
  final String email;
  final List<ProviderReview> reviews;

  double priceFor(HomeService? service) {
    if (service == null) return price;
    final exact = servicePrices[service.id];
    if (exact != null) return exact;

    String normalize(String value) {
      final normalized = value.toLowerCase()
          .replaceAll(RegExp(r'[_\-\s]+'), '');
      if (normalized.contains('home')) return 'homevisit';
      if (normalized.contains('online')) return 'online';
      if (normalized.contains('inperson') || normalized.contains('clinic')) {
        return 'inperson';
      }
      return normalized;
    }
    final requestedMode = normalize(service.id);
    final matchingPrices = servicePrices.entries
        .where((entry) =>
            normalize(serviceDeliveryModes[entry.key] ?? '') == requestedMode)
        .map((entry) => entry.value)
        .toList();
    if (matchingPrices.isEmpty) return price;
    return matchingPrices.reduce((a, b) => a < b ? a : b);
  }

  int? providerServiceIdFor(HomeService service) =>
      providerServiceIds[service.id];

  int? serviceIdFor(HomeService service) => serviceIds[service.id];

  String organizationFor(HomeService service) =>
      serviceOrganizationNames[service.id] ?? organization;

  String deliveryModeFor(HomeService service) =>
      serviceDeliveryModes[service.id] ?? service.id;
}

class PatientAppointment {
  PatientAppointment({
    required this.id,
    required this.provider,
    required this.service,
    required this.date,
    required this.time,
    required this.price,
    this.address = '',
    this.status = 'Pending',
    this.providerServiceId,
    this.visitNotes = '',
  });

  final String id;
  final HealthcareProvider provider;
  final HomeService service;
  final DateTime date;
  final String time;
  final double price;
  final String address;
  final String status;
  final int? providerServiceId;
  final String visitNotes;
  PatientReview? review;
}

class PatientReview {
  PatientReview({
    required this.appointmentId,
    required this.providerId,
    required this.rating,
    required this.comment,
    required this.tags,
    required this.createdAt,
  });

  final String appointmentId;
  final String providerId;
  final int rating;
  final String comment;
  final List<String> tags;
  final DateTime createdAt;
}


class ProviderReview {
  const ProviderReview({
    required this.patientName,
    required this.rating,
    required this.comment,
    this.createdAt,
  });

  final String patientName;
  final double rating;
  final String comment;
  final DateTime? createdAt;
}
