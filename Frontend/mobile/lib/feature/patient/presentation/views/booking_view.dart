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
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String _time = '';
  bool _submitting = false;
  String? _bookingError;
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

  int get _durationMinutes => widget.provider.serviceDurations[_service.id] ?? 30;

  List<String> get _times {
    final weekday = const [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday',
      'Friday', 'Saturday', 'Sunday',
    ][_date.weekday - 1];
    final mode = _serviceMode;
    final matching = widget.provider.schedules.where((schedule) =>
        schedule.dayOfWeek.toLowerCase() == weekday.toLowerCase() &&
        _normalizedMode(schedule.deliveryMode) == mode);
    final slots = <String>[];
    for (final schedule in matching) {
      final start = _parseTime(schedule.startTime);
      final end = _parseTime(schedule.endTime);
      if (start == null || end == null) continue;
      var cursor = start;
      while (cursor + _durationMinutes <= end) {
        slots.add(_formatTime(cursor));
        cursor += _durationMinutes;
      }
    }
    return slots.toSet().toList()..sort((a, b) => _minutes(a).compareTo(_minutes(b)));
  }

  int? _parseTime(String value) {
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return hour * 60 + minute;
  }

  int _minutes(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2}) (AM|PM)$').firstMatch(value);
    if (match == null) return 0;
    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (match.group(3) == 'PM' && hour != 12) hour += 12;
    if (match.group(3) == 'AM' && hour == 12) hour = 0;
    return hour * 60 + minute;
  }

  String _formatTime(int minutes) {
    final hour24 = minutes ~/ 60;
    final minute = minutes % 60;
    final suffix = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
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
    _time = _times.isEmpty ? '' : _times.first;
  }
  @override void dispose() { _address.dispose(); _notes.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) {
    final price = widget.provider.priceFor(_service);
    final canBook = _offeredServices.isNotEmpty &&
        widget.provider.providerServiceIdFor(_service) != null &&
        _times.isNotEmpty && !_submitting;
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
        const SizedBox(height: 22),
        const _Title('Appointment Type'),
        const SizedBox(height: 9),
        DropdownMenu<HomeService>(
          key: ValueKey(_service.id),
          initialSelection: _service,
          expandedInsets: EdgeInsets.zero,
          menuHeight: 280,
          requestFocusOnTap: false,
          textStyle: const TextStyle(color: PatientUiTheme.text, fontSize: 14),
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
          dropdownMenuEntries: _offeredServices.map((service) => DropdownMenuEntry<HomeService>(
            value: service,
            label: service.title,
            leadingIcon: Icon(service.icon, size: 19, color: PatientUiTheme.primary),
          )).toList(),
          onSelected: (service) {
            if (service == null) return;
            setState(() {
              _service = service;
              _time = _times.isEmpty ? '' : _times.first;
              _bookingError = null;
            });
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
            final date = DateTime.now().add(Duration(days: i + 1));
            final selected = date.day == _date.day && date.month == _date.month;
            return InkWell(
              onTap: () => setState(() { _date = date; _time = _times.isEmpty ? '' : _times.first; _bookingError = null; }),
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
        if (_times.isEmpty)
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: PatientUiTheme.border)),
            child: const Text('No working hours are configured for this service on the selected day. Please choose another date.',
                style: TextStyle(color: PatientUiTheme.muted, fontSize: 11, height: 1.4)),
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
        if (_isClinic) ...[
          const SizedBox(height: 20),
          const _Title('Clinic Location'),
          const SizedBox(height: 7),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13), border: Border.all(color: PatientUiTheme.border)), child: Row(children: [const Icon(Icons.location_on_outlined, color: PatientUiTheme.primary), const SizedBox(width: 9), Expanded(child: Text(widget.provider.organization, style: const TextStyle(color: PatientUiTheme.text, fontWeight: FontWeight.w600)))])),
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
