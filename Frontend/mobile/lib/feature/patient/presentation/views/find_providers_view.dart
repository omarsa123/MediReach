import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/data/local/patient_review_store.dart';

import '../theme/patient_ui_theme.dart';
import '../widgets/patient_search_field.dart';
import '../widgets/patient_section_header.dart';
import '../widgets/provider_card.dart';
import '../widgets/provider_filters_bottom_sheet.dart';
import '../widgets/provider_type_chips.dart';
import 'provider_details_view.dart';
import '../widgets/patient_bottom_navigation.dart';
import '../widgets/patient_snack_bar.dart';
import 'patient_home_view.dart';
import 'patient_messages_view.dart';
import 'patient_appointments_view.dart';
import 'patient_profile_view.dart';

class FindProvidersView extends StatefulWidget {
  const FindProvidersView({
    super.key,
    this.initialService,
    this.onProviderSelected,
    this.showBottomNavigation = true,
  });

  final HomeService? initialService;
  final ValueChanged<HealthcareProvider>? onProviderSelected;
  final bool showBottomNavigation;

  @override
  State<FindProvidersView> createState() => _FindProvidersViewState();
}

class _FindProvidersViewState extends State<FindProvidersView> {
  final TextEditingController _searchController = TextEditingController();

  ProviderType _selectedType = ProviderType.all;
  final Set<String> _selectedSpecialties = <String>{};
  double _minPrice = 0;
  double _maxPrice = 1000;
  double _minRating = 0;
  DateTime? _availableDate;
  TimeOfDay? _availableTime;
  final Set<String> _sortBy = <String>{};
  bool _showSortOptions = false;
  String _searchQuery = '';
  List<HealthcareProvider> _providers = [];
  bool _loadingProviders = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    final service = widget.initialService;
    if (service != null && service.providerTypes.length == 1) {
      _selectedType = service.providerTypes.first;
    }
    _maxPrice = 5000;
    _loadProviders();
  }

  Future<void> _loadProviders() async {
    try {
      final providers = await context.read<PatientCubit>().searchProviders(
        deliveryMode: widget.initialService == null ? null : _deliveryModeFor(widget.initialService!),
      );
      if (!mounted) return;
      setState(() {
        _providers = providers;
        _loadingProviders = false;
        _loadError = null;
        final ceiling = _calculatePriceCeiling(providers);
        _maxPrice = ceiling > 0 ? ceiling : 5000;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingProviders = false;
        _loadError = error.toString();
      });
    }
  }

  String? _deliveryModeFor(HomeService service) {
    switch (service.id) {
      case 'home_visit': return 'HomeVisit';
      case 'online_consultation': return 'Online';
      case 'clinic_appointment': return 'InPerson';
      default: return null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  double _calculatePriceCeiling(List<HealthcareProvider> providers) {
    final prices = providers.expand((provider) {
      if (widget.initialService != null) {
        return [provider.priceFor(widget.initialService)];
      }
      return provider.servicePrices.values;
    });
    return prices.fold<double>(0, (max, price) => price > max ? price : max);
  }

  double get _priceCeiling {
    final maxPrice = _calculatePriceCeiling(_providers);
    return maxPrice > 0 ? maxPrice : 5000;
  }

  int get _activeFilterCount =>
      (_selectedSpecialties.isNotEmpty ? 1 : 0) +
      ((_minPrice > 0 || _maxPrice < _priceCeiling) ? 1 : 0) +
      (_minRating > 0 ? 1 : 0) +
      ((_availableDate != null || _availableTime != null) ? 1 : 0);

  String get _sortLabel {
    if (_sortBy.isEmpty) return 'Recommended';
    final labels = <String>[];
    if (_sortBy.contains('Highest rated')) labels.add('Highest rated');
    if (_sortBy.contains('Lowest price')) labels.add('Lowest price');
    return labels.join(' + ');
  }

  List<HealthcareProvider> get _filteredProviders {
    var result = _providers.where((provider) {
      final serviceTypes = widget.initialService?.providerTypes;
      final matchesService = serviceTypes == null ||
          serviceTypes.isEmpty ||
          serviceTypes.contains(provider.type);
      final matchesType = _selectedType == ProviderType.all ||
          provider.type == _selectedType;
      final matchesSpecialty = _selectedSpecialties.isEmpty ||
          _selectedSpecialties.contains(provider.specialty);
      final query = _searchQuery.trim().toLowerCase();
      final matchesAvailability = _matchesAvailability(provider);
      final matchesSearch = query.isEmpty ||
          provider.name.toLowerCase().contains(query) ||
          provider.specialty.toLowerCase().contains(query) ||
          provider.organization.toLowerCase().contains(query) ||
          provider.type.label.toLowerCase().contains(query);
      return matchesService &&
          matchesType &&
          matchesSpecialty &&
          matchesAvailability &&
          matchesSearch &&
          provider.priceFor(widget.initialService) >= _minPrice &&
          provider.priceFor(widget.initialService) <= _maxPrice &&
          PatientReviewStore.averageRating(provider) >= _minRating;
    }).toList();

    // Fixed multi-sort priority: highest rating first, then lowest price.
    // Recommended (no selected criteria) preserves the source order.
    if (_sortBy.isNotEmpty) {
      result.sort((a, b) {
        if (_sortBy.contains('Highest rated')) {
          final ratingComparison = PatientReviewStore.averageRating(b)
              .compareTo(PatientReviewStore.averageRating(a));
          if (ratingComparison != 0) return ratingComparison;
        }
        if (_sortBy.contains('Lowest price')) {
          final priceComparison = a.priceFor(widget.initialService)
              .compareTo(b.priceFor(widget.initialService));
          if (priceComparison != 0) return priceComparison;
        }
        return 0;
      });
    }
    return result;
  }

  bool _matchesAvailability(HealthcareProvider provider) {
    if (_availableDate == null && _availableTime == null) return true;
    if (provider.schedules.isEmpty) return false;

    const weekdays = <int, List<String>>{
      DateTime.monday: ['monday', 'mon'],
      DateTime.tuesday: ['tuesday', 'tue', 'tues'],
      DateTime.wednesday: ['wednesday', 'wed'],
      DateTime.thursday: ['thursday', 'thu', 'thur', 'thurs'],
      DateTime.friday: ['friday', 'fri'],
      DateTime.saturday: ['saturday', 'sat'],
      DateTime.sunday: ['sunday', 'sun'],
    };
    int? minutes(String value) {
      final parts = value.trim().split(':');
      if (parts.length < 2) return null;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1].substring(0, 2));
      if (hour == null || minute == null) return null;
      return hour * 60 + minute;
    }

    final wantedDay = _availableDate == null
        ? null : weekdays[_availableDate!.weekday]!;
    final wantedTime = _availableTime == null
        ? null : _availableTime!.hour * 60 + _availableTime!.minute;
    final requestedMode = widget.initialService == null
        ? null : _deliveryModeFor(widget.initialService!)?.toLowerCase();

    return provider.schedules.any((schedule) {
      final day = schedule.dayOfWeek.trim().toLowerCase();
      if (wantedDay != null && !wantedDay.contains(day)) return false;
      if (requestedMode != null && schedule.deliveryMode.trim().isNotEmpty) {
        final mode = schedule.deliveryMode.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
        final requested = requestedMode.replaceAll(RegExp(r'[^a-z]'), '');
        if (mode != requested) return false;
      }
      if (wantedTime != null) {
        final start = minutes(schedule.startTime);
        final end = minutes(schedule.endTime);
        if (start == null || end == null || wantedTime < start || wantedTime > end) return false;
      }
      return true;
    });
  }

  Future<void> _openFilters() async {
    final result = await ProviderFiltersBottomSheet.show(
      context,
      initialSpecialties: _selectedSpecialties,
      availableSpecialties: _providers
          .where((provider) => (_selectedType == ProviderType.all ||
              provider.type == _selectedType))
          .where((provider) => (widget.initialService == null ||
              widget.initialService!.providerTypes.isEmpty ||
              widget.initialService!.providerTypes.contains(provider.type)))
          .map((provider) => provider.specialty)
          .toSet()
          .toList(),
      initialMinPrice: _minPrice,
      initialMaxPrice: _maxPrice,
      initialMinRating: _minRating,
      priceCeiling: _priceCeiling,
      ratingFilterAvailable: false,
      initialAvailableDate: _availableDate,
      initialAvailableTime: _availableTime,
    );
    if (result == null || !mounted) return;
    setState(() {
      _selectedSpecialties
        ..clear()
        ..addAll(result.specialties);
      _minPrice = result.minPrice;
      _maxPrice = result.maxPrice;
      _minRating = result.minRating;
      _availableDate = result.availableDate;
      _availableTime = result.availableTime;
    });
  }

  Widget _sortOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    bool isRecommended = false,
    int? priority,
  }) {
    return Material(
      color: selected ? PatientUiTheme.softPrimary : const Color(0xFFFAFCFC),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected
                ? PatientUiTheme.primary.withOpacity(.35)
                : PatientUiTheme.border),
          ),
          child: Row(children: [
            Container(
              width: 34, height: 34,
              decoration: BoxDecoration(
                color: selected ? Colors.white : const Color(0xFFF0F5F5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: selected ? PatientUiTheme.primary : PatientUiTheme.muted),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(
                  color: selected ? PatientUiTheme.primaryDark : PatientUiTheme.text,
                  fontSize: 11, fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 9)),
              ],
            )),
            if (priority != null)
              Container(
                width: 22, height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: PatientUiTheme.primary, shape: BoxShape.circle),
                child: Text('$priority', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              )
            else
              Icon(
                isRecommended
                    ? (selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded)
                    : (selected ? Icons.check_circle_rounded : Icons.circle_outlined),
                color: selected ? PatientUiTheme.primary : const Color(0xFFB8C5C5),
                size: 19,
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final providers = _filteredProviders;
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: const Text(
          'Find Providers',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
        ),
      ),
      bottomNavigationBar: widget.showBottomNavigation
          ? PatientBottomNavigation(
              selectedIndex: 1,
              onDestinationSelected: (index) {
                if (index == 1) return;
                if (index == 0) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientHomeView()));
                } else if (index == 2) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientAppointmentsView()));
                } else if (index == 4) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientProfileView()));
                } else if (index == 3) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PatientMessagesView()));
                }
              },
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PatientSearchField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  onFilterTap: _openFilters,
                  activeFilterCount: _activeFilterCount,
                  hintText: 'Search by name, specialty or center...',
                ),
                const SizedBox(height: 20),
                const PatientSectionHeader(title: 'Provider type'),
                const SizedBox(height: 10),
                ProviderTypeChips(
                  selected: _selectedType,
                  availableTypes: widget.initialService == null
                      ? ProviderType.values
                      : [ProviderType.all, ...widget.initialService!.providerTypes],
                  onSelected: (type) {
                    setState(() {
                      _selectedType = type;
                      _selectedSpecialties.clear();
                    });
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${providers.length} providers found',
                        style: const TextStyle(
                          color: PatientUiTheme.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _showSortOptions = !_showSortOptions),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.swap_vert_rounded, color: PatientUiTheme.primary, size: 18),
                            const SizedBox(width: 4),
                            Text(
                              _sortLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: PatientUiTheme.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Icon(_showSortOptions ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                color: PatientUiTheme.primary, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_showSortOptions) ...[
                  Container(
                    margin: const EdgeInsets.only(top: 8, bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(17),
                      border: Border.all(color: PatientUiTheme.border),
                      boxShadow: [
                        BoxShadow(
                          color: PatientUiTheme.primaryDark.withOpacity(.055),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34, height: 34,
                              decoration: BoxDecoration(
                                color: PatientUiTheme.softPrimary,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(Icons.sort_rounded,
                                  color: PatientUiTheme.primary, size: 19),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Sort results', style: TextStyle(
                                  color: PatientUiTheme.text,
                                  fontSize: 13, fontWeight: FontWeight.w800,
                                )),
                                SizedBox(height: 2),
                                Text('Choose one or more sorting priorities', style: TextStyle(
                                  color: PatientUiTheme.muted, fontSize: 10,
                                )),
                              ],
                            )),
                            if (_sortBy.isNotEmpty)
                              TextButton(
                                onPressed: () => setState(() => _sortBy.clear()),
                                style: TextButton.styleFrom(
                                  foregroundColor: PatientUiTheme.primary,
                                  textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                ),
                                child: const Text('Clear'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _sortOptionTile(
                          title: 'Recommended',
                          subtitle: 'Our default provider order',
                          icon: Icons.auto_awesome_rounded,
                          selected: _sortBy.isEmpty,
                          onTap: () => setState(() => _sortBy.clear()),
                          isRecommended: true,
                        ),
                        const SizedBox(height: 7),
                        _sortOptionTile(
                          title: 'Highest rated',
                          subtitle: 'Unavailable: rating data is not returned by this API',
                          icon: Icons.star_rounded,
                          selected: false,
                          onTap: () => PatientSnackBar.show(
                            context,
                            message: 'Provider ratings are not available yet.',
                            type: PatientSnackBarType.info,
                          ),
                        ),
                        const SizedBox(height: 7),
                        _sortOptionTile(
                          title: 'Lowest price',
                          subtitle: 'More affordable consultations first',
                          icon: Icons.payments_outlined,
                          selected: _sortBy.contains('Lowest price'),
                          priority: _sortBy.contains('Lowest price') ? (_sortBy.contains('Highest rated') ? 2 : 1) : null,
                          onTap: () => setState(() {
                            if (_sortBy.contains('Lowest price')) {
                              _sortBy.remove('Lowest price');
                            } else {
                              _sortBy.add('Lowest price');
                            }
                          }),
                        ),
                        if (_sortBy.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7FAFA),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'When multiple options are selected, rating is applied first, then price.',
                              style: TextStyle(color: PatientUiTheme.muted, fontSize: 10, height: 1.35),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (_activeFilterCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      spacing: 7,
                      children: [
                        ..._selectedSpecialties.map((specialty) => InputChip(
                          label: Text(specialty),
                          onDeleted: () => setState(
                            () => _selectedSpecialties.remove(specialty),
                          ),
                        )),
                        if (_minPrice > 0 || _maxPrice < _priceCeiling)
                          InputChip(
                            label: Text('EGP ${_minPrice.round()} - ${_maxPrice.round()}'),
                            onDeleted: () => setState(() {
                              _minPrice = 0;
                              _maxPrice = _priceCeiling;
                            }),
                          ),
                        if (_minRating > 0)
                          InputChip(
                            label: Text('${_minRating.toStringAsFixed(1)}+ rating'),
                            onDeleted: () => setState(() => _minRating = 0),
                          ),
                      ],
                    ),
                  ),
                if (_loadingProviders)
                  const Padding(
                    padding: EdgeInsets.only(top: 70),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_loadError != null)
                  _buildLoadError()
                else if (providers.isEmpty)
                  _buildEmptyState()
                else
                  ...providers.map(
                    (provider) => Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: ProviderCard(
                        provider: provider,
                        selectedService: widget.initialService,
                        onTap: () {
                          if (widget.onProviderSelected != null) {
                            widget.onProviderSelected!(provider);
                          } else {
                            Navigator.push(context, MaterialPageRoute(
                              builder: (_) => ProviderDetailsView(provider: provider, initialService: widget.initialService),
                            ));
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadError() {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 46, color: PatientUiTheme.muted),
          const SizedBox(height: 12),
          const Text('Could not load providers', style: TextStyle(fontWeight: FontWeight.w700, color: PatientUiTheme.text)),
          const SizedBox(height: 6),
          Text(_loadError ?? 'Please try again.', textAlign: TextAlign.center, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
          TextButton(onPressed: () { setState(() { _loadingProviders = true; _loadError = null; }); _loadProviders(); }, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 75),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded,
              size: 54, color: PatientUiTheme.muted.withOpacity(.6)),
          const SizedBox(height: 12),
          const Text(
            'No providers found',
            style: TextStyle(
              color: PatientUiTheme.text,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Try changing your search or filters.',
            style: TextStyle(color: PatientUiTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedType = ProviderType.all;
                _selectedSpecialties.clear();
                _minPrice = 0;
                _maxPrice = _priceCeiling;
                _minRating = 0;
                _searchController.clear();
                _searchQuery = '';
              });
            },
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }
}
