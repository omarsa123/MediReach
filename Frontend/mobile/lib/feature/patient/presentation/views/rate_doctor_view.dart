import 'package:flutter/material.dart';
import 'package:medireach/feature/patient/data/models/patient_ui_models.dart';

import '../theme/patient_ui_theme.dart';

class RateDoctorView extends StatefulWidget {
  const RateDoctorView({super.key, required this.appointment});

  final PatientAppointment appointment;

  @override
  State<RateDoctorView> createState() => _RateDoctorViewState();
}

class _RateDoctorViewState extends State<RateDoctorView> {
  final _commentController = TextEditingController();
  int _rating = 0;
  final Set<String> _selectedTags = {};

  static const _feedbackTags = [
    'Professional',
    'Friendly',
    'Explained clearly',
    'On time',
    'Caring',
    'Good experience',
  ];

  String get _ratingLabel => switch (_rating) {
        1 => 'Poor',
        2 => 'Fair',
        3 => 'Good',
        4 => 'Very good',
        5 => 'Excellent',
        _ => 'Tap a star to rate your experience',
      };

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final provider = widget.appointment.provider;
    return Scaffold(
      backgroundColor: PatientUiTheme.background,
      appBar: AppBar(
        title: const Text('Rate Doctor',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: PatientUiTheme.border),
              ),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: PatientUiTheme.softPrimary,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    alignment: Alignment.center,
                    child: Text(provider.initials,
                        style: const TextStyle(
                            color: PatientUiTheme.primaryDark,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 12),
                  Text(provider.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: PatientUiTheme.text,
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('${provider.specialty} · ${provider.organization}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: PatientUiTheme.muted, fontSize: 11)),
                  const SizedBox(height: 12),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: PatientUiTheme.softPrimary,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text('Appointment ${widget.appointment.id}',
                        style: const TextStyle(
                            color: PatientUiTheme.primaryDark,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
              decoration: _cardDecoration(),
              child: Column(
                children: [
                  const Text('How was your experience?',
                      style: TextStyle(
                          color: PatientUiTheme.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 7),
                  const Text('Your feedback matters to us',
                      style: TextStyle(
                          color: PatientUiTheme.muted, fontSize: 11)),
                  const SizedBox(height: 17),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final value = index + 1;
                      return IconButton(
                        onPressed: () => setState(() => _rating = value),
                        splashRadius: 25,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        constraints: const BoxConstraints(),
                        icon: Icon(
                          value <= _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 39,
                          color: value <= _rating
                              ? PatientUiTheme.warning
                              : const Color(0xFFD4DEDE),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: Text(
                      _ratingLabel,
                      key: ValueKey(_rating),
                      style: const TextStyle(
                          color: PatientUiTheme.primaryDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('What did you like?',
                      style: TextStyle(
                          color: PatientUiTheme.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  const Text('Choose all that apply · Optional',
                      style: TextStyle(
                          color: PatientUiTheme.muted, fontSize: 10)),
                  const SizedBox(height: 13),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _feedbackTags.map((tag) {
                      final selected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: selected,
                        showCheckmark: false,
                        onSelected: (value) => setState(() {
                          value ? _selectedTags.add(tag) : _selectedTags.remove(tag);
                        }),
                        backgroundColor: Colors.white,
                        selectedColor: PatientUiTheme.softPrimary,
                        side: BorderSide(
                          color: selected
                              ? PatientUiTheme.primary.withOpacity(.5)
                              : PatientUiTheme.border,
                        ),
                        labelStyle: TextStyle(
                          color: selected
                              ? PatientUiTheme.primaryDark
                              : PatientUiTheme.text,
                          fontSize: 10,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: _cardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Share more about your visit',
                      style: TextStyle(
                          color: PatientUiTheme.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  const Text('Your review is optional',
                      style: TextStyle(
                          color: PatientUiTheme.muted, fontSize: 10)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _commentController,
                    minLines: 4,
                    maxLines: 6,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Tell us about your experience with the doctor...',
                      hintStyle: const TextStyle(
                          color: PatientUiTheme.muted, fontSize: 12),
                      filled: true,
                      fillColor: PatientUiTheme.background,
                      contentPadding: const EdgeInsets.all(13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: PatientUiTheme.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: PatientUiTheme.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: PatientUiTheme.primary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 53,
              child: FilledButton(
                onPressed: null,
                style: FilledButton.styleFrom(
                  backgroundColor: PatientUiTheme.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 17),
                    SizedBox(width: 9),
                    Text('Rating not available yet',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'The current backend has rating logic but does not mount its API route. Your feedback will not be submitted until that route is exposed.',
              textAlign: TextAlign.center,
              style: TextStyle(color: PatientUiTheme.muted, fontSize: 10, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PatientUiTheme.border),
      );
}
