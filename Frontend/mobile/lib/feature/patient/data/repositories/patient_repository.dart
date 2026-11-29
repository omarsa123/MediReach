import 'package:flutter/material.dart';

import '../models/patient_ui_models.dart';
import '../datasources/patient_remote_data_source.dart';

class PatientRepository {
  PatientRepository({PatientRemoteDataSource? remote})
      : _remote = remote ?? PatientRemoteDataSource();

  final PatientRemoteDataSource _remote;

  static const _homeVisit = HomeService(
    id: 'home_visit',
    title: 'Home Visit',
    description: 'Care at your doorstep',
    icon: Icons.home_outlined,
    providerTypes: ProviderType.values,
  );
  static const _online = HomeService(
    id: 'online_consultation',
    title: 'Online Consultation',
    description: 'Consult online',
    icon: Icons.video_call_outlined,
    providerTypes: [ProviderType.doctor],
  );
  static const _inPerson = HomeService(
    id: 'clinic_appointment',
    title: 'In-person Appointment',
    description: 'Visit the provider location',
    icon: Icons.local_hospital_outlined,
    providerTypes: ProviderType.values,
  );

  HomeService _serviceForMode(dynamic raw) {
    switch ((raw ?? '').toString().toLowerCase()) {
      case 'homevisit':
      case 'home_visit':
      case 'home visit':
        return _homeVisit;
      case 'online':
        return _online;
      case 'inperson':
      case 'in_person':
      case 'in person':
        return _inPerson;
      default:
        return _inPerson;
    }
  }

  ProviderType _providerType(dynamic raw) {
    switch ((raw ?? '').toString().toLowerCase()) {
      case 'nurse':
        return ProviderType.nurse;
      case 'physiotherapist':
        return ProviderType.physiotherapist;
      case 'labspecialist':
      case 'lab_specialist':
        return ProviderType.labTechnician;
      case 'doctor':
      default:
        return ProviderType.doctor;
    }
  }

  double _double(dynamic value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

  int _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  String _string(dynamic value, [String fallback = '']) =>
      value == null ? fallback : value.toString();

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'P';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }

  List<HealthcareProvider> _providersFromRows(List<Map<String, dynamic>> rows) {
    final grouped = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final id = _string(row['providerId']);
      if (id.isEmpty) continue;
      final entry = grouped.putIfAbsent(id, () {
        final name = _string(row['name'], 'Provider');
        return {
          'id': id,
          'name': name,
          'type': _providerType(row['providerType']),
          'specialty': _string(row['specialization'], 'General'),
          'organization': _string(row['organizationName'], 'Independent provider'),
          'profilePictureUrl': row['profilePictureUrl'],
          'experienceYears': _int(row['experienceYears']),
          'qualification': _string(row['qualification']),
          'servicePrices': <String, double>{},
          'providerServiceIds': <String, int>{},
          'serviceDurations': <String, int>{},
          'serviceNames': <String, String>{},
          'serviceDescriptions': <String, String>{},
          'serviceDeliveryModes': <String, String>{},
        };
      });

      final mode = _serviceForMode(row['deliveryMode']);
      final serviceId = _int(row['providerServiceId']);
      if (serviceId > 0) {
        (entry['servicePrices'] as Map<String, double>)[mode.id] =
            _double(row['price']);
        (entry['providerServiceIds'] as Map<String, int>)[mode.id] = serviceId;
        (entry['serviceDurations'] as Map<String, int>)[mode.id] = _int(row['durationMinutes']) > 0 ? _int(row['durationMinutes']) : 30;
        final serviceName = _firstString(row, ['serviceName']);
        if (serviceName.isNotEmpty) (entry['serviceNames'] as Map<String, String>)[mode.id] = serviceName;
        final description = _firstString(row, ['serviceDescription', 'description', 'details']);
        if (description.isNotEmpty) (entry['serviceDescriptions'] as Map<String, String>)[mode.id] = description;
        (entry['serviceDeliveryModes'] as Map<String, String>)[mode.id] = _string(row['deliveryMode']);
      }
    }

    return grouped.values.map((entry) {
      final name = entry['name'] as String;
      final prices = entry['servicePrices'] as Map<String, double>;
      return HealthcareProvider(
        id: entry['id'] as String,
        name: name,
        type: entry['type'] as ProviderType,
        specialty: entry['specialty'] as String,
        organization: entry['organization'] as String,
        rating: 0,
        reviewCount: 0,
        price: prices.values.isEmpty ? 0 : prices.values.reduce((a, b) => a < b ? a : b),
        initials: _initials(name),
        profilePictureUrl: entry['profilePictureUrl']?.toString(),
        experienceYears: _int(entry['experienceYears']),
        qualification: _string(entry['qualification']),
        servicePrices: Map.unmodifiable(prices),
        providerServiceIds: Map.unmodifiable(entry['providerServiceIds'] as Map<String, int>),
        serviceDurations: Map.unmodifiable(entry['serviceDurations'] as Map<String, int>),
        serviceNames: Map.unmodifiable(entry['serviceNames'] as Map<String, String>),
        serviceDescriptions: Map.unmodifiable(entry['serviceDescriptions'] as Map<String, String>),
        serviceDeliveryModes: Map.unmodifiable(entry['serviceDeliveryModes'] as Map<String, String>),
      );
    }).toList();
  }

  double _firstDouble(Map<String, dynamic> map, List<String> keys, [double fallback = 0]) {
    for (final key in keys) {
      final value = map[key];
      if (value != null) return _double(value);
    }
    return fallback;
  }

  int _firstInt(Map<String, dynamic> map, List<String> keys, [int fallback = 0]) {
    for (final key in keys) {
      final value = map[key];
      if (value != null) return _int(value);
    }
    return fallback;
  }

  String _firstString(Map<String, dynamic> map, List<String> keys, [String fallback = '']) {
    for (final key in keys) {
      final value = map[key];
      if (value != null && value.toString().trim().isNotEmpty) return value.toString();
    }
    return fallback;
  }

  HealthcareProvider _providerFromDetails(Map<String, dynamic> row) {
    final name = _firstString(row, ['name', 'fullName', 'providerName'], 'Provider');
    final services = row['services'] is List
        ? (row['services'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    final prices = <String, double>{};
    final ids = <String, int>{};
    final durations = <String, int>{};
    final serviceNames = <String, String>{};
    final serviceDescriptions = <String, String>{};
    final serviceDeliveryModes = <String, String>{};
    for (final service in services) {
      final providerServiceId = _int(service['providerServiceId']);
      if (providerServiceId <= 0) continue;

      // Use the actual ProviderService ID as the key. This prevents two
      // different database services with the same delivery mode from
      // overwriting each other in the details screen.
      final key = providerServiceId.toString();
      prices[key] = _double(service['price']);
      ids[key] = providerServiceId;
      durations[key] = _int(service['durationMinutes']) > 0
          ? _int(service['durationMinutes'])
          : 30;

      final serviceName = _firstString(service, ['serviceName']);
      if (serviceName.isNotEmpty) serviceNames[key] = serviceName;

      final description = _firstString(service, ['details']);
      if (description.isNotEmpty) serviceDescriptions[key] = description;

      serviceDeliveryModes[key] = _firstString(service, ['deliveryMode']);
    }

    final schedules = row['schedules'] is List
        ? (row['schedules'] as List).whereType<Map>().map((e) {
            final map = Map<String, dynamic>.from(e);
            return ProviderSchedule(
              dayOfWeek: _firstString(map, ['dayOfWeek', 'day']),
              startTime: _firstString(map, ['startTime', 'start']),
              endTime: _firstString(map, ['endTime', 'end']),
              deliveryMode: _firstString(map, ['deliveryMode', 'mode']),
            );
          }).toList()
        : <ProviderSchedule>[];

    final ratingSummary = row['ratingSummary'] is Map
        ? Map<String, dynamic>.from(row['ratingSummary'])
        : row['ratings'] is Map ? Map<String, dynamic>.from(row['ratings']) : <String, dynamic>{};
    final rating = _firstDouble(row, ['averageRating', 'avgRating', 'rating', 'ratingAverage'],
        _firstDouble(ratingSummary, ['average', 'averageRating', 'avgRating', 'rating']));
    final reviewCount = _firstInt(row, ['reviewCount', 'reviewsCount', 'totalReviews'],
        _firstInt(ratingSummary, ['count', 'reviewCount', 'total']));
    final rawReviews = row['reviews'] ?? row['patientReviews'];
    final reviews = rawReviews is List
        ? rawReviews.whereType<Map>().map((raw) {
            final review = Map<String, dynamic>.from(raw);
            final patient = review['patient'] is Map
                ? Map<String, dynamic>.from(review['patient']) : <String, dynamic>{};
            return ProviderReview(
              patientName: _firstString(review, ['patientName', 'userName', 'name'],
                  _firstString(patient, ['name', 'fullName'], 'Patient')),
              rating: _firstDouble(review, ['rating', 'score', 'stars']),
              comment: _firstString(review, ['comment', 'review', 'feedback', 'message']),
              createdAt: DateTime.tryParse(_firstString(review, ['createdAt', 'date', 'reviewDate'])),
            );
          }).toList()
        : <ProviderReview>[];

    final verifiedRaw = row['isVerified'] ?? row['verified'] ?? row['verificationStatus'];
    final isVerified = verifiedRaw is bool
        ? verifiedRaw
        : verifiedRaw?.toString().toLowerCase() == 'approved' ||
            verifiedRaw?.toString().toLowerCase() == 'true';

    // The provider details endpoint returns organizationName on each active
    // assigned service row. Do not invent a fallback organization label.
    final organization = services
        .map((service) => _firstString(
            service, ['organizationName', 'organization', 'clinicName']))
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');

    return HealthcareProvider(
      id: _firstString(row, ['providerId', 'id']),
      name: name,
      type: _providerType(row['providerType'] ?? row['type']),
      specialty: _firstString(row, ['specialization', 'specialty']),
      organization: organization,
      rating: rating,
      reviewCount: reviewCount > 0 ? reviewCount : reviews.length,
      price: prices.values.isEmpty ? 0 : prices.values.reduce((a, b) => a < b ? a : b),
      initials: _initials(name),
      isVerified: isVerified,
      experienceYears: _firstInt(row, ['experienceYears', 'yearsOfExperience']),
      qualification: _firstString(row, ['qualification', 'qualifications', 'degree']),
      profilePictureUrl: _firstString(row, ['profilePictureUrl', 'profileImage', 'avatarUrl']).isEmpty
          ? null : _firstString(row, ['profilePictureUrl', 'profileImage', 'avatarUrl']),
      servicePrices: Map.unmodifiable(prices),
      providerServiceIds: Map.unmodifiable(ids),
      serviceDurations: Map.unmodifiable(durations),
      serviceNames: Map.unmodifiable(serviceNames),
      serviceDescriptions: Map.unmodifiable(serviceDescriptions),
      serviceDeliveryModes: Map.unmodifiable(serviceDeliveryModes),
      schedules: schedules,
      // Only fields actually returned by PatientModel.getProviderDetails.
      // The current backend does not return about/bio or provider email.
      about: '',
      address: _firstString(row, ['address']),
      phone: _firstString(row, ['phone']),
      email: '',
      reviews: List.unmodifiable(reviews),
    );
  }

  DateTime _date(dynamic value) =>
      DateTime.tryParse(_string(value)) ?? DateTime.now();

  String _displayTime(dynamic value) {
    final raw = _string(value);
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = parts[1].padLeft(2, '0');
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:$minute $suffix';
  }

  PatientAppointment _appointmentFromJson(Map<String, dynamic> row) {
    final mode = _serviceForMode(row['deliveryMode']);
    final providerName = _string(row['providerName'], 'Provider');
    final provider = HealthcareProvider(
      id: _string(row['providerId']),
      name: providerName,
      type: ProviderType.doctor,
      specialty: _string(row['specialization'], 'Healthcare provider'),
      organization: _string(row['organizationName'], 'Provider location'),
      rating: 0,
      reviewCount: 0,
      price: _double(row['priceAtBooking']),
      initials: _initials(providerName),
      profilePictureUrl: _string(row['providerProfilePicture']).isEmpty
          ? null
          : _string(row['providerProfilePicture']),
      servicePrices: {mode.id: _double(row['priceAtBooking'])},
      providerServiceIds: {mode.id: _int(row['providerServiceId'])},
    );
    final serviceName = _string(row['serviceName']);
    final service = HomeService(
      id: mode.id,
      title: serviceName.isEmpty ? mode.title : serviceName,
      description: mode.description,
      icon: mode.icon,
      providerTypes: mode.providerTypes,
    );
    return PatientAppointment(
      id: _string(row['appointmentId']),
      provider: provider,
      service: service,
      date: _date(row['appointmentDate']),
      time: _displayTime(row['startTime']),
      price: _double(row['priceAtBooking']),
      address: _string(row['visitAddress']),
      status: _string(row['status'], 'Pending'),
      providerServiceId: _int(row['providerServiceId']),
      visitNotes: _string(row['visitNotes']),
    );
  }

  Future<Map<String, dynamic>> getPatientProfile() => _remote.getProfile();

  Future<Map<String, dynamic>> updatePatientProfile(
    Map<String, dynamic> patientFields,
  ) => _remote.updatePatientProfile(patientFields);

  Future<Map<String, dynamic>> updateUserProfile(
    Map<String, dynamic> userFields,
  ) => _remote.updateUserProfile(userFields);

  Future<List<HealthcareProvider>> searchProviders({
    String? search,
    String? providerType,
    String? deliveryMode,
    double? maxPrice,
  }) async {
    final rows = await _remote.searchProviders(
      search: search,
      providerType: providerType,
      deliveryMode: deliveryMode,
      maxPrice: maxPrice,
    );
    return _providersFromRows(rows);
  }

  Future<HealthcareProvider> getProviderDetails(String providerId) async {
    final row = await _remote.getProviderDetails(providerId);
    return _providerFromDetails(row);
  }

  Future<List<PatientAppointment>> getAppointments({String? status}) async {
    final rows = await _remote.getAppointments(status: status);
    return rows.map(_appointmentFromJson).toList();
  }

  Future<PatientAppointment> createAppointment({
    required HealthcareProvider provider,
    required HomeService service,
    required DateTime date,
    required String startTime,
    required int durationMinutes,
    String? address,
    String? notes,
  }) async {
    final providerServiceId = provider.providerServiceIdFor(service);
    if (providerServiceId == null || providerServiceId <= 0) {
      throw StateError('This service is not linked to an active provider service.');
    }
    final start = _to24Hour(startTime);
    final startDateTime = DateTime(date.year, date.month, date.day, start.$1, start.$2);
    final endDateTime = startDateTime.add(Duration(minutes: durationMinutes));
    final response = await _remote.createAppointment(
      providerServiceId: providerServiceId,
      appointmentDate: '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      startTime: '${startDateTime.hour.toString().padLeft(2, '0')}:${startDateTime.minute.toString().padLeft(2, '0')}:00',
      endTime: '${endDateTime.hour.toString().padLeft(2, '0')}:${endDateTime.minute.toString().padLeft(2, '0')}:00',
      visitAddress: address,
      visitNotes: notes,
    );
    // Reuse the response's appointment identifier/status and the selected UI data.
    return PatientAppointment(
      id: _string(response['appointmentId']),
      provider: provider,
      service: service,
      date: date,
      time: startTime,
      price: provider.priceFor(service),
      address: address ?? '',
      status: _string(response['status'], 'Pending'),
      providerServiceId: providerServiceId,
      visitNotes: notes ?? '',
    );
  }

  Future<void> cancelAppointment(String appointmentId) async {
    await _remote.cancelAppointment(appointmentId);
  }

  (int, int) _to24Hour(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false)
        .firstMatch(value.trim());
    if (match == null) {
      final parts = value.split(':');
      return (int.tryParse(parts.first) ?? 9, int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0);
    }
    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final suffix = match.group(3)!.toUpperCase();
    if (suffix == 'PM' && hour != 12) hour += 12;
    if (suffix == 'AM' && hour == 12) hour = 0;
    return (hour, minute);
  }
}
