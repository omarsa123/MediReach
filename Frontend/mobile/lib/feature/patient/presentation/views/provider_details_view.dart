import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';

import '../theme/patient_ui_theme.dart';
import 'booking_view.dart';
import '../widgets/patient_network_avatar.dart';

class ProviderDetailsView extends StatefulWidget {
  const ProviderDetailsView({
    super.key,
    required this.provider,
    this.initialService,
  });

  final HealthcareProvider provider;
  final HomeService? initialService;

  @override
  State<ProviderDetailsView> createState() => _ProviderDetailsViewState();
}

class _ProviderDetailsViewState extends State<ProviderDetailsView> {
  HealthcareProvider? _loadedProvider;
  bool _loadingDetails = true;
  String? _detailsError;

  HealthcareProvider get _currentProvider => _loadedProvider ?? widget.provider;

  @override
  void initState() {
    super.initState();
    _loadProviderDetails();
  }

  Future<void> _loadProviderDetails() async {
    if (mounted) {
      setState(() {
        _loadingDetails = true;
        _detailsError = null;
      });
    }
    try {
      final details = await context.read<PatientCubit>().getProviderDetails(widget.provider.id);
      if (!mounted) return;
      setState(() {
        _loadedProvider = details;
        _loadingDetails = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        // Keep technical/network details out of the patient-facing screen.
        _detailsError = 'Unable to load provider details.';
        _loadingDetails = false;
      });
    }
  }

  List<HomeService> get _offeredServices {
    if (_loadedProvider == null) return const [];
    final services = _currentProvider.servicePrices.keys.map((id) {
      final mode = _currentProvider.serviceDeliveryModes[id] ?? '';
      return HomeService(
        id: id,
        title: _currentProvider.serviceNames[id] ?? 'Service',
        description: _currentProvider.serviceDescriptions[id] ?? '',
        icon: _iconForDeliveryMode(mode),
        providerTypes: ProviderType.values,
      );
    }).toList();

    // Keep all in-person offers together, followed by Online, then Home Visit.
    int order(HomeService service) {
      switch (_normalizedMode(
        _currentProvider.serviceDeliveryModes[service.id] ?? '',
      )) {
        case 'inperson':
          return 0;
        case 'online':
          return 1;
        case 'homevisit':
          return 2;
        default:
          return 3;
      }
    }

    services.sort((a, b) => order(a).compareTo(order(b)));
    return services;
  }

  String _normalizedMode(String value) {
    final mode = value.toLowerCase().replaceAll('_', '').replaceAll('-', '').replaceAll(' ', '');
    if (mode.contains('home')) return 'homevisit';
    if (mode.contains('online')) return 'online';
    if (mode.contains('inperson') || mode.contains('clinic')) return 'inperson';
    return mode;
  }

  IconData _iconForDeliveryMode(String mode) {
    switch (mode.toLowerCase()) {
      case 'homevisit':
      case 'home_visit':
        return Icons.home_outlined;
      case 'online':
        return Icons.video_call_outlined;
      case 'inperson':
      case 'in_person':
        return Icons.local_hospital_outlined;
      default:
        return Icons.medical_services_outlined;
    }
  }


  @override
  Widget build(BuildContext context) {
    final provider = _currentProvider;
    final offered = _offeredServices;
    final requestedMode = widget.initialService?.id;
    final selectedService = offered.cast<HomeService?>().firstWhere(
      (service) => service != null &&
          _normalizedMode(_currentProvider.serviceDeliveryModes[service.id] ?? '') ==
              _normalizedMode(requestedMode ?? ''),
      orElse: () => offered.isNotEmpty ? offered.first : null,
    );

    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: Text(
          _pageTitle(provider.type),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: PatientUiTheme.primary,
              disabledBackgroundColor: PatientUiTheme.primary.withOpacity(.35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _loadedProvider == null || offered.isEmpty || _loadingDetails || provider.schedules.isEmpty ? null : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BookingView(
                          provider: provider,
                          initialService: selectedService,
                        ),
                      ),
                    ),
            child: Text(
              'Continue to booking',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
      body: _loadingDetails
          ? const Center(child: CircularProgressIndicator())
          : _detailsError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 38, color: PatientUiTheme.muted),
                        const SizedBox(height: 12),
                        Text(_detailsError!, textAlign: TextAlign.center,
                            style: const TextStyle(color: PatientUiTheme.muted)),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: _loadProviderDetails, child: const Text('Try again')),
                      ],
                    ),
                  ),
                )
              : ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: PatientUiTheme.border),
            ),
            child: Column(
              children: [
                PatientNetworkAvatar(
                  radius: 37,
                  imageUrl: provider.profilePictureUrl,
                  backgroundColor: PatientUiTheme.softPrimary,
                  iconSize: 36,
                  iconColor: PatientUiTheme.primaryDark,
                ),
                const SizedBox(height: 10),
                Text(
                  provider.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PatientUiTheme.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _providerRoleLabel(provider),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: PatientUiTheme.muted,
                    fontSize: 12,
                  ),
                ),
                if (provider.isVerified) ...[
                  const SizedBox(height: 6),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.verified_user_rounded,
                          color: PatientUiTheme.primary, size: 15),
                      SizedBox(width: 5),
                      Text(
                        'Verified',
                        style: TextStyle(
                          color: PatientUiTheme.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        value: provider.experienceYears > 0
                            ? '${provider.experienceYears} yrs' : '—',
                        label: 'Experience',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatCard(
                        value: provider.homeVisitCount > 0
                            ? provider.homeVisitCount.toString() : '—',
                        label: 'Home visits',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatCard(
                        value: provider.reviewCount > 0
                            ? provider.rating.toStringAsFixed(1) : '—',
                        label: 'Rating',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (provider.about.trim().isNotEmpty) ...[
            const SizedBox(height: 22),
            const _SectionTitle('About'),
            const SizedBox(height: 8),
            Text(provider.about, style: const TextStyle(color: PatientUiTheme.muted, height: 1.55, fontSize: 13)),
          ],
          const SizedBox(height: 20),
          const _SectionTitle('Professional Information'),
          const SizedBox(height: 10),
          if (provider.address.trim().isNotEmpty) _InfoTile(icon: Icons.location_on_outlined, title: 'Address', value: provider.address),
          if (provider.phone.trim().isNotEmpty) _InfoTile(icon: Icons.phone_outlined, title: 'Phone', value: provider.phone),
          if (provider.email.trim().isNotEmpty) _InfoTile(icon: Icons.email_outlined, title: 'Email', value: provider.email),
          if (provider.experienceYears > 0)
            _InfoTile(
              icon: Icons.work_outline_rounded,
              title: 'Experience',
              value: '${provider.experienceYears} years',
            ),
          if (provider.qualification.isNotEmpty)
            _InfoTile(
              icon: Icons.school_outlined,
              title: 'Qualification',
              value: provider.qualification,
            ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: _SectionTitle('Available Services')),
              if (offered.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: PatientUiTheme.softPrimary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${offered.length} ${offered.length == 1 ? 'service' : 'services'}',
                    style: const TextStyle(
                      color: PatientUiTheme.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (offered.isEmpty)
            const Text(
              'No services are currently available.',
              style: TextStyle(color: PatientUiTheme.muted, fontSize: 12),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: PatientUiTheme.border),
              ),
              child: Column(
                children: [
                  for (var index = 0; index < offered.length; index++) ...[
                    Builder(builder: (context) {
                      final service = offered[index];
                      final price = provider.priceFor(service);
                      final mode = _normalizedMode(
                        provider.serviceDeliveryModes[service.id] ?? '',
                      );
                      final organization =
                          provider.serviceOrganizationNames[service.id] ?? '';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: PatientUiTheme.softPrimary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                service.icon,
                                color: PatientUiTheme.primary,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    service.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: PatientUiTheme.text,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (mode == 'inperson' &&
                                      organization.trim().isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      organization,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: PatientUiTheme.muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'EGP ${price.toStringAsFixed(0)}',
                              maxLines: 1,
                              style: const TextStyle(
                                color: PatientUiTheme.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (index != offered.length - 1)
                      Divider(height: 1, thickness: 1, color: PatientUiTheme.border),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 12),
          const _SectionTitle('Patient Reviews'),
          const SizedBox(height: 10),
          if (provider.reviews.isEmpty)
            const Text(
              'This provider has not been rated yet.',
              style: TextStyle(color: PatientUiTheme.muted, fontSize: 12, height: 1.4),
            )
          else
            ...provider.reviews.map((review) => _ReviewCard(
              name: review.patientName,
              rating: review.rating.toStringAsFixed(1),
              comment: review.comment.isEmpty ? 'No written comment.' : review.comment,
            )),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  String _providerRoleLabel(HealthcareProvider provider) {
    switch (provider.type) {
      case ProviderType.doctor:
        return provider.specialty.trim().isNotEmpty
            ? 'Doctor · ${provider.specialty}' : 'Doctor';
      case ProviderType.nurse:
        return 'Registered Nurse';
      case ProviderType.physiotherapist:
        return 'Physiotherapist';
      case ProviderType.labTechnician:
        return 'Lab Technician';
      case ProviderType.all:
        return 'Healthcare Provider';
    }
  }

  String _pageTitle(ProviderType type) {
    switch (type) {
      case ProviderType.doctor:
        return 'Doctor Profile';
      case ProviderType.nurse:
        return 'Nurse Profile';
      case ProviderType.physiotherapist:
        return 'Physiotherapist Profile';
      case ProviderType.labTechnician:
        return 'Lab Technician Profile';
      case ProviderType.all:
        return 'Healthcare Provider Profile';
    }
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 55),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
        decoration: BoxDecoration(
          color: PatientUiTheme.background,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PatientUiTheme.text,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PatientUiTheme.muted,
                fontSize: 9,
              ),
            ),
          ],
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: PatientUiTheme.text,
        ),
      );
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: PatientUiTheme.primary, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: PatientUiTheme.muted,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    softWrap: true,
                    style: const TextStyle(
                      color: PatientUiTheme.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.name,
    required this.rating,
    required this.comment,
  });

  final String name;
  final String rating;
  final String comment;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: PatientUiTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: PatientUiTheme.text,
                  ),
                ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.star_rounded,
                    size: 15, color: Color(0xFFF2A93B)),
                Text(
                  rating,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              comment,
              style: const TextStyle(
                color: PatientUiTheme.muted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
}
