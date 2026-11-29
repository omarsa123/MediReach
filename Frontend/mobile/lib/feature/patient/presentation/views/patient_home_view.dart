import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/core/services/user_preferences.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/data/local/patient_mock_data.dart';
import '../theme/patient_ui_theme.dart';
import '../widgets/home_service_card.dart';
import '../widgets/patient_bottom_navigation.dart';
import '../widgets/patient_section_header.dart';
import '../widgets/provider_card.dart';
import 'find_providers_view.dart';
import 'provider_details_view.dart';
import 'patient_appointments_view.dart';
import 'patient_profile_view.dart';
import 'appointment_detail_view.dart';

class PatientHomeView extends StatefulWidget {
  const PatientHomeView({
    super.key,
    this.onFindProviders,
    this.onServiceSelected,
    this.onProviderSelected,
  });

  final VoidCallback? onFindProviders;
  final ValueChanged<HomeService>? onServiceSelected;
  final ValueChanged<HealthcareProvider>? onProviderSelected;

  @override
  State<PatientHomeView> createState() => _PatientHomeViewState();
}

class _PatientHomeViewState extends State<PatientHomeView> {
  int _selectedTab = 0;
  HomeService? _initialService;
  List<HealthcareProvider> _topProviders = [];
  List<HomeService> _homeServices = [];
  PatientAppointment? _nextAppointment;
  String _patientName = 'Patient';
  bool _homeLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHomeData();
  }

  Future<void> _loadHomeData() async {
    // Show the name saved during login immediately; the profile API can update it later.
    final cachedUser = await UserPreferences.getUserInfo();
    final cachedName = (cachedUser['name'] ?? '').trim();
    if (mounted && cachedName.isNotEmpty) {
      setState(() => _patientName = cachedName);
    }

    final cubit = context.read<PatientCubit>();

    // Load each section independently. A failed profile request must not hide
    // providers or appointments that were fetched successfully (and vice versa).
    final providersFuture = cubit.searchProviders().then<Object?>((value) => value)
        .catchError((_) => <HealthcareProvider>[]);
    final appointmentsFuture = cubit.getAppointments().then<Object?>((value) => value)
        .catchError((_) => <PatientAppointment>[]);
    final profileFuture = cubit.getPatientProfile().then<Object?>((value) => value)
        .catchError((_) => <String, dynamic>{});

    final results = await Future.wait<Object?>([
      providersFuture,
      appointmentsFuture,
      profileFuture,
    ]);
    if (!mounted) return;

    final providers = results[0] as List<HealthcareProvider>;
    final appointments = results[1] as List<PatientAppointment>;
    final profile = results[2] as Map<String, dynamic>;

    final upcoming = appointments
        .where((a) =>
            a.status.toLowerCase() != 'cancelled' &&
            a.date.isAfter(DateTime.now().subtract(const Duration(days: 1))))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final nestedUser = profile['user'];
    final apiName = (profile['name'] ??
            (nestedUser is Map ? nestedUser['name'] : null) ??
            '')
        .toString()
        .trim();
    if (apiName.isNotEmpty) {
      await UserPreferences.saveUserName(apiName);
    }

    if (!mounted) return;
    setState(() {
      _topProviders = providers.take(3).toList();
      _homeServices = _servicesFromProviders(providers);
      _nextAppointment = upcoming.isEmpty ? null : upcoming.first;
      if (apiName.isNotEmpty) {
        _patientName = apiName;
      } else if (_patientName.trim().isEmpty) {
        _patientName = 'Patient';
      }
      _homeLoading = false;
    });
  }

  List<HomeService> _servicesFromProviders(List<HealthcareProvider> providers) {
    final byMode = <String, HomeService>{};
    for (final provider in providers) {
      for (final serviceKey in provider.servicePrices.keys) {
        final rawMode = provider.serviceDeliveryModes[serviceKey] ?? '';
        final mode = rawMode.toLowerCase().replaceAll('_', '').replaceAll('-', '').replaceAll(' ', '');
        if (mode.isEmpty || byMode.containsKey(mode)) continue;
        final fallback = PatientMockData.services.firstWhere(
          (item) {
            final id = item.id.toLowerCase();
            if (mode == 'homevisit') return id == 'home_visit';
            if (mode == 'online') return id == 'online_consultation';
            if (mode == 'inperson') return id == 'clinic_appointment';
            return false;
          },
          orElse: () => PatientMockData.services.last,
        );
        byMode[mode] = HomeService(
          id: fallback.id,
          title: provider.serviceNames[serviceKey] ?? fallback.title,
          description: provider.serviceDescriptions[serviceKey] ?? fallback.description,
          icon: fallback.icon,
          providerTypes: fallback.providerTypes,
        );
      }
    }
    return byMode.values.toList();
  }

  void _openProviders({HomeService? service}) {
    if (service != null && widget.onServiceSelected != null) {
      widget.onServiceSelected!(service);
      return;
    }
    if (service == null && widget.onFindProviders != null) {
      widget.onFindProviders!();
      return;
    }
    setState(() {
      _initialService = service;
      _selectedTab = 1;
    });
  }

  void _openProvider(HealthcareProvider provider, {HomeService? service}) {
    if (widget.onProviderSelected != null) {
      widget.onProviderSelected!(provider);
      return;
    }
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => ProviderDetailsView(provider: provider, initialService: service),
    ));
  }

  void _onDestinationSelected(int index) {
    if (index == 0 || index == 1) {
      setState(() {
        _selectedTab = index;
        if (index == 1) _initialService = null;
      });
    } else if (index == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientAppointmentsView()));
    } else if (index == 4) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientProfileView()));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const _ComingSoonView(title: 'Messages')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      body: IndexedStack(
        index: _selectedTab,
        children: [
          _buildHomeContent(),
          FindProvidersView(
            key: ValueKey(_initialService?.id ?? 'all-providers'),
            initialService: _initialService,
            showBottomNavigation: false,
            onProviderSelected: (provider) => _openProvider(provider, service: _initialService),
          ),
        ],
      ),
      bottomNavigationBar: PatientBottomNavigation(
        selectedIndex: _selectedTab,
        onDestinationSelected: _onDestinationSelected,
      ),
    );
  }

  Widget _buildHomeContent() {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _buildHeader(),
                const SizedBox(height: 22),
                _buildGreeting(),
                const SizedBox(height: 18),
                const SizedBox(height: 27),
                PatientSectionHeader(
                  title: 'Choose Your Appointment Type',
                  actionLabel: 'Browse providers',
                  onAction: () => _openProviders(),
                ),
                const SizedBox(height: 14),
                _buildServices(),
                const SizedBox(height: 28),
                PatientSectionHeader(
                  title: 'Top Healthcare Providers',
                  actionLabel: 'See all',
                  onAction: () => _openProviders(),
                ),
                const SizedBox(height: 14),
                if (_homeLoading && _topProviders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_topProviders.isEmpty)
                  const Text('No providers are available right now.',
                      style: TextStyle(color: PatientUiTheme.muted, fontSize: 12))
                else
                  ..._topProviders.map(
                    (provider) => Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: ProviderCard(
                        provider: provider,
                        compact: true,
                        onTap: () => _openProvider(provider),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                _buildAppointmentPreview(),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: PatientUiTheme.softPrimary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.health_and_safety_outlined, color: PatientUiTheme.primary),
        ),
        const SizedBox(width: 10),
        const Text('Medireach', style: TextStyle(
          color: PatientUiTheme.primaryDark, fontSize: 19, fontWeight: FontWeight.w800,
        )),
        const Spacer(),
        IconButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _ComingSoonView(title: 'Notifications'))),
          icon: const Icon(Icons.notifications_none_rounded, color: PatientUiTheme.text),
        ),
        const CircleAvatar(
          radius: 17, backgroundColor: PatientUiTheme.softPrimary,
          child: Icon(Icons.person_outline, color: PatientUiTheme.primary),
        ),
      ],
    );
  }

  Widget _buildGreeting() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: PatientUiTheme.primaryDark, borderRadius: BorderRadius.circular(19)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Welcome back', style: TextStyle(color: Colors.white70, fontSize: 12)),
          const SizedBox(height: 5),
          Text(_patientName, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('Your health, our priority. How can we help you today?', style: TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildServices() {
    if (_homeLoading && _homeServices.isEmpty) {
      return const SizedBox(
        height: 104,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_homeServices.isEmpty) {
      return const SizedBox(
        height: 104,
        child: Center(
          child: Text(
            'No appointment services are available right now.',
            style: TextStyle(color: PatientUiTheme.muted, fontSize: 12),
          ),
        ),
      );
    }
    return SizedBox(
      height: 104,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Keep part of the next card visible to make horizontal scrolling discoverable.
          final cardWidth = (constraints.maxWidth * 0.78).clamp(250.0, 292.0);
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.only(end: 20, bottom: 3),
            physics: const BouncingScrollPhysics(),
            itemCount: _homeServices.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final service = _homeServices[index];
              return SizedBox(
                width: cardWidth,
                child: HomeServiceCard(
                  service: service,
                  onTap: () => _openProviders(service: service),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildAppointmentPreview() {
    final appointment = _nextAppointment;
    return InkWell(
      onTap: appointment == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => AppointmentDetailView(appointment: appointment))),
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(color: PatientUiTheme.softPrimary, borderRadius: BorderRadius.circular(17)),
        child: Row(children: [
          const Icon(Icons.calendar_month_outlined, color: PatientUiTheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your next appointment', style: TextStyle(color: PatientUiTheme.text, fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(appointment == null ? 'No upcoming appointments' : '${appointment.date.day}/${appointment.date.month}/${appointment.date.year} · ${appointment.time}', style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
          ])),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: PatientUiTheme.primary),
        ]),
      ),
    );
  }
}

class _ComingSoonView extends StatelessWidget {
  const _ComingSoonView({required this.title});
  final String title;
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: PatientUiTheme.background,
    appBar: AppBar(title: Text(title)),
    body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.construction_outlined, size: 46, color: PatientUiTheme.primary),
      const SizedBox(height: 12),
      Text('$title will be available soon', style: const TextStyle(color: PatientUiTheme.muted)),
    ])),
  );
}
