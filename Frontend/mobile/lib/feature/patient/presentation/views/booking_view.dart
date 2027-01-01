import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:medireach/feature/patient/view_model/patient_cubit.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';
import 'package:medireach/feature/patient/data/local/patient_mock_data.dart';
import '../theme/patient_ui_theme.dart';
import 'booking_confirmation_view.dart';
import '../widgets/patient_snack_bar.dart';

class BookingView extends StatefulWidget {
  const BookingView({super.key, required this.provider, this.initialService});
  final HealthcareProvider provider;
  final HomeService? initialService;
  @override State<BookingView> createState() => _BookingViewState();
}
class _BookingViewState extends State<BookingView> {
  late HomeService _service;
  DateTime _date = DateTime.now();
  String _time = '';
  bool _submitting = false;
  String? _bookingError;
  List<String> _availableTimes = const [];
  bool _loadingAvailability = false;
  int _availabilityRequestId = 0;
  final _address = TextEditingController(text: '12 El Tahrir Street, Cairo');
  final _notes = TextEditingController();
  String _normalizedMode(String raw) {
    final value = raw.toLowerCase().replaceAll('_', '').replaceAll('-', '').replaceAll(' ', '');
    if (value.contains('home')) return 'homevisit';
    if (value.contains('online')) return 'online';
    if (value.contains('inperson') || value.contains('clinic')) return 'inperson';
    return value;
  }

  String get _serviceMode {
    final backendMode = widget.provider.serviceDeliveryModes[_service.id] ?? '';
    if (backendMode.isNotEmpty) return _normalizedMode(backendMode);
    final label = '${_service.id} ${_service.title}'.toLowerCase();
    if (label.contains('home')) return 'homevisit';
    if (label.contains('online')) return 'online';
    return 'inperson';
  }

  List<HomeService> get _offeredServices {
    return widget.provider.servicePrices.keys.map((serviceKey) {
      final mode = widget.provider.serviceDeliveryModes[serviceKey] ?? '';
      final normalizedMode = _normalizedMode(mode);
      final fallback = PatientMockData.services.firstWhere(
        (service) => _normalizedMode(service.id) == normalizedMode,
        orElse: () => PatientMockData.services.last,
      );
      return HomeService(
        id: serviceKey,
        title: widget.provider.serviceNames[serviceKey] ?? fallback.title,
        description: widget.provider.serviceDescriptions[serviceKey] ?? fallback.description,
        icon: fallback.icon,
        providerTypes: fallback.providerTypes,
      );
    }).toList();
  }

  // Keep the appointment choices grouped in the same order everywhere:
  // In-Person first, then Online, then Home Visit. The original order is
  // preserved inside each group so different hospitals remain separate.
  List<HomeService> get _orderedOfferedServices {
    final services = _offeredServices;
    int rank(HomeService service) {
      final configuredMode = widget.provider.serviceDeliveryModes[service.id] ?? '';
      final inferredMode = configuredMode.isNotEmpty
          ? configuredMode
          : '${service.id} ${service.title}';
      switch (_normalizedMode(inferredMode)) {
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

    final indexedServices = services.asMap().entries.toList();
    indexedServices.sort((a, b) {
      final byMode = rank(a.value).compareTo(rank(b.value));
      return byMode != 0 ? byMode : a.key.compareTo(b.key);
    });
    return indexedServices.map((entry) => entry.value).toList();
  }

  int get _durationMinutes => widget.provider.serviceDurations[_service.id] ?? 30;

  List<String> get _times => _availableTimes;

  String _serviceOrganization(HomeService service) =>
      widget.provider.serviceOrganizationNames[service.id] ??
      widget.provider.organization;
  String _serviceOrganizationType(HomeService service) =>
    widget.provider.serviceOrganizationTypes[service.id] ?? '';

  Future<void> _loadAvailability() async {
    final requestId = ++_availabilityRequestId;
    final serviceId = widget.provider.providerServiceIdFor(_service);
    if (serviceId == null) {
      if (!mounted || requestId != _availabilityRequestId) return;
      setState(() {
        _availableTimes = const [];
        _loadingAvailability = false;
        _time = '';
      });
      return;
    }

    setState(() {
      _loadingAvailability = true;
      _availableTimes = const [];
      _time = '';
      _bookingError = null;
    });

    try {
      final times = await context.read<PatientCubit>().getProviderAvailability(
            provider: widget.provider,
            service: _service,
            date: _date,
          );
      if (!mounted || requestId != _availabilityRequestId) return;
      setState(() {
        _availableTimes = times;
        _time = times.isEmpty ? '' : times.first;
        _loadingAvailability = false;
      });
    } catch (_) {
      if (!mounted || requestId != _availabilityRequestId) return;
      setState(() {
        _availableTimes = const [];
        _time = '';
        _loadingAvailability = false;
        _bookingError = 'Unable to load available times. Please try again.';
      });
    }
  }

  bool get _needsAddress => _serviceMode == 'homevisit';
  bool get _isClinic => _serviceMode == 'inperson';
  bool get _isOnline => _serviceMode == 'online';

  @override void initState() {
    super.initState();
    final offered = _offeredServices;
    final requestedMode = widget.initialService == null
        ? null
        : _normalizedMode(widget.initialService!.id);
    _service = offered.firstWhere(
      (service) => service.id == widget.initialService?.id ||
          (requestedMode != null &&
              _normalizedMode(widget.provider.serviceDeliveryModes[service.id] ?? '') == requestedMode),
      orElse: () => offered.isNotEmpty ? offered.first : PatientMockData.services.first,
    );
    _loadAvailability();
  }
  @override void dispose() { _address.dispose(); _notes.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) {
    final price = widget.provider.priceFor(_service);
    final canBook = _offeredServices.isNotEmpty &&
        widget.provider.providerServiceIdFor(_service) != null &&
        _times.isNotEmpty && !_loadingAvailability && !_submitting;
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(title: const Text('Book Appointment', style: TextStyle(fontWeight: FontWeight.w700))),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 15),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: PatientUiTheme.border)),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('Total price', style: TextStyle(color: PatientUiTheme.muted, fontSize: 11)),
              Text('EGP ${price.toStringAsFixed(0)}', style: const TextStyle(color: PatientUiTheme.text, fontSize: 19, fontWeight: FontWeight.w800)),
            ])),
            SizedBox(height: 48, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: PatientUiTheme.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: canBook ? _confirm : null,
              child: Text(_submitting ? 'Booking...' : 'Confirm Booking'),
            )),
          ]),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 10, 20, 24), children: [
        _ProviderSummary(provider: widget.provider),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: PatientUiTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selected Service',
                style: TextStyle(
                  color: PatientUiTheme.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _service.title,
                style: const TextStyle(
                  color: PatientUiTheme.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              if (_serviceMode == 'inperson' &&
                  _serviceOrganization(_service).trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.local_hospital_outlined,
                        size: 14, color: PatientUiTheme.muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _serviceOrganization(_service),
                        style: const TextStyle(
                          color: PatientUiTheme.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const Divider(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Service Price',
                    style: TextStyle(
                      color: PatientUiTheme.muted,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'EGP ${price.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: PatientUiTheme.primary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const _Title('Appointment Type'),
        const SizedBox(height: 9),
        DropdownMenu<HomeService>(
          key: ValueKey(_service.id),
          initialSelection: _service,
          expandedInsets: EdgeInsets.zero,
          menuHeight: 320,
          requestFocusOnTap: false,
          menuStyle: MenuStyle(
            backgroundColor: const WidgetStatePropertyAll(Colors.white),
            surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
            elevation: const WidgetStatePropertyAll(8),
            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: 6)),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: PatientUiTheme.border),
              ),
            ),
          ),
          textStyle: const TextStyle(
            color: PatientUiTheme.text,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: PatientUiTheme.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: PatientUiTheme.primary, width: 1.4),
            ),
          ),
          dropdownMenuEntries: _orderedOfferedServices.map((service) {
            final mode = _normalizedMode(
              widget.provider.serviceDeliveryModes[service.id] ?? '',
            );
            final organization = widget.provider.serviceOrganizationNames[service.id] ?? '';
            final servicePrice = widget.provider.priceFor(service);
            return DropdownMenuEntry<HomeService>(
              value: service,
              // Keep the selected field compact; the expanded menu uses the
              // richer two/three-line layout below.
              label: service.title,
              style: ButtonStyle(
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                ),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                ),
              ),
              labelWidget: SizedBox(
                width: 225,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PatientUiTheme.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (mode == 'inperson' && organization.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.local_hospital_outlined,
                              size: 12, color: PatientUiTheme.muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              organization,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: PatientUiTheme.muted,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'EGP ${servicePrice.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: PatientUiTheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                ),
              ),
              trailingIcon: const Icon(Icons.expand_more_rounded),
              leadingIcon: Icon(service.icon, size: 19, color: PatientUiTheme.primary),
            );
          }).toList(),
          onSelected: (service) {
            if (service == null) return;
            setState(() {
              _service = service;
              _bookingError = null;
            });
            _loadAvailability();
          },
        ),
        const SizedBox(height: 8),
        Text(
          _isOnline
              ? 'Your consultation will take place through a video call at the scheduled time.'
              : _isClinic
                  ? 'Arrive at the clinic at your selected appointment time.'
                  : 'The healthcare provider will visit the address you provide.',
          style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11, height: 1.4),
        ),
        const SizedBox(height: 20),
        const _Title('Choose Date'),
        const SizedBox(height: 10),
        SizedBox(height: 92, child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: 7,
          separatorBuilder: (_, __) => const SizedBox(width: 9),
          itemBuilder: (context, i) {
            final today = DateTime.now();
            final date = DateTime(today.year, today.month, today.day).add(Duration(days: i));
            final selected = date.day == _date.day && date.month == _date.month;
            return InkWell(
              onTap: () {
                setState(() {
                  _date = date;
                  _bookingError = null;
                });
                _loadAvailability();
              },
              borderRadius: BorderRadius.circular(13),
              child: Container(width: 62, padding: const EdgeInsets.symmetric(vertical: 10), decoration: BoxDecoration(color: selected ? PatientUiTheme.primary : Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: selected ? PatientUiTheme.primary : PatientUiTheme.border)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_weekday(date.weekday), style: TextStyle(color: selected ? Colors.white70 : PatientUiTheme.muted, fontSize: 10)),
                  const SizedBox(height: 5),
                  Text('${date.day}', style: TextStyle(color: selected ? Colors.white : PatientUiTheme.text, fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(_month(date.month), style: TextStyle(color: selected ? Colors.white70 : PatientUiTheme.muted, fontSize: 10)),
                ]),
              ),
            );
          },
        )),
        const SizedBox(height: 20),
        const _Title('Available Time Slots'),
        const SizedBox(height: 10),
        if (_loadingAvailability)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_times.isEmpty)
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: PatientUiTheme.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _bookingError ?? 'No available time slots for this service on the selected day. Please choose another date.',
                  style: const TextStyle(
                    color: PatientUiTheme.muted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                if (_bookingError != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _loadAvailability,
                      child: const Text('Retry'),
                    ),
                  ),
              ],
            ),
          )
        else
          SizedBox(
            height: 43,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _times.length,
              separatorBuilder: (_, __) => const SizedBox(width: 9),
              itemBuilder: (context, index) {
                final time = _times[index];
                final selected = time == _time;
                return ChoiceChip(
                  label: Text(time),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _time = time;
                    _bookingError = null;
                  }),
                  selectedColor: PatientUiTheme.softPrimary,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: selected ? PatientUiTheme.primary : PatientUiTheme.border),
                  labelStyle: TextStyle(
                    color: selected ? PatientUiTheme.primaryDark : PatientUiTheme.text,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
        if (_bookingError != null) ...[
          const SizedBox(height: 10),
          Text(_bookingError!, style: const TextStyle(color: Colors.red, fontSize: 11)),
        ],
        if (_serviceOrganization(_service).trim().isNotEmpty) ...[
          const SizedBox(height: 20),
          _Title(_isClinic ? 'Organization Location' : 'Service Organization'),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: PatientUiTheme.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.business_outlined, color: PatientUiTheme.primary),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _serviceOrganization(_service),
                        style: const TextStyle(
                          color: PatientUiTheme.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (_serviceOrganizationType(_service).isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          _serviceOrganizationType(_service),
                          style: const TextStyle(
                            color: PatientUiTheme.muted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_needsAddress) ...[
          const SizedBox(height: 20),
          const _Title('Home Visit Address'),
          const SizedBox(height: 9),
          TextField(controller: _address, maxLines: 1, minLines: 1, decoration: _decoration('Enter your full address', icon: Icons.location_on_outlined)),
        ],
        const SizedBox(height: 20),
        const _Title('Additional Notes'),
        const SizedBox(height: 9),
        TextField(controller: _notes, maxLines: 3, decoration: _decoration('Any instructions for the provider?')),
      ]),
    );
  }
  Future<void> _confirm() async {
    if (_needsAddress && _address.text.trim().isEmpty) {
      PatientSnackBar.show(
        context,
        message: 'Please enter the address for your home visit.',
        type: PatientSnackBarType.error,
      );
      return;
    }
    if (_time.isEmpty || !_times.contains(_time)) {
      PatientSnackBar.show(
        context,
        message: 'Choose one of the available appointment times to continue.',
        type: PatientSnackBarType.error,
      );
      return;
    }
    setState(() { _submitting = true; _bookingError = null; });
    try {
      final appointment = await context.read<PatientCubit>().createAppointment(
        provider: widget.provider,
        service: _service,
        date: _date,
        startTime: _time,
        durationMinutes: _durationMinutes,
        address: _needsAddress ? _address.text.trim() : null,
        notes: _notes.text.trim(),
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => BookingConfirmationView(appointment: appointment),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final raw = error.toString().toLowerCase();
      final message = raw.contains('time') || raw.contains('slot')
          ? 'This time is no longer available. Please choose another time.'
          : raw.contains('network') || raw.contains('socket') || raw.contains('connection')
              ? 'Connection problem. Check your internet and try again.'
              : raw.contains('session') || raw.contains('unauthorized')
                  ? 'Your session has expired. Please sign in again.'
                  : 'We couldn’t complete your booking. Please try again.';
      setState(() {
        _submitting = false;
        _bookingError = message;
      });
      _loadAvailability();
      PatientSnackBar.show(
        context,
        message: message,
        type: PatientSnackBarType.error,
      );
    }
  }
  InputDecoration _decoration(String hint, {IconData? icon}) => InputDecoration(
    hintText: hint, isDense: true,
    prefixIcon: icon == null ? null : Icon(icon, color: PatientUiTheme.muted, size: 19),
    prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 42),
    filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: PatientUiTheme.border)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: PatientUiTheme.border)),
  );
  String _weekday(int d) => ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'][d-1];
  String _month(int m) => ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][m-1];
}

class _Title extends StatelessWidget { const _Title(this.text); final String text; @override Widget build(BuildContext context) => Text(text, style: const TextStyle(color: PatientUiTheme.text, fontWeight: FontWeight.w800, fontSize: 15)); }
class _ProviderSummary extends StatelessWidget {
  const _ProviderSummary({required this.provider}); final HealthcareProvider provider;
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: PatientUiTheme.border)),
    child: Row(children: [CircleAvatar(backgroundColor: PatientUiTheme.softPrimary, child: Text(provider.initials, style: const TextStyle(color: PatientUiTheme.primaryDark, fontWeight: FontWeight.w800))), const SizedBox(width: 11), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(provider.name, style: const TextStyle(fontWeight: FontWeight.w700, color: PatientUiTheme.text)), const SizedBox(height: 3), Text(provider.specialty, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 11))]))]),
  );
}
