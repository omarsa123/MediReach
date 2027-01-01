import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/patient_ui_theme.dart';
import 'patient_snack_bar.dart';

class ProviderFilterResult {
  const ProviderFilterResult({
    required this.specialties,
    required this.minPrice,
    required this.maxPrice,
    required this.minRating,
    required this.availableDate,
    required this.availableTime,
  });

  final Set<String> specialties;
  final double minPrice;
  final double maxPrice;
  final double minRating;
  final DateTime? availableDate;
  final TimeOfDay? availableTime;
}

class ProviderFiltersBottomSheet extends StatefulWidget {
  const ProviderFiltersBottomSheet({
    super.key,
    required this.initialSpecialties,
    required this.availableSpecialties,
    required this.initialMinPrice,
    required this.initialMaxPrice,
    required this.initialMinRating,
    required this.priceCeiling,
    this.ratingFilterAvailable = true,
    this.initialAvailableDate,
    this.initialAvailableTime,
  });

  final Set<String> initialSpecialties;
  final List<String> availableSpecialties;
  final double initialMinPrice;
  final double initialMaxPrice;
  final double initialMinRating;
  final double priceCeiling;
  final bool ratingFilterAvailable;
  final DateTime? initialAvailableDate;
  final TimeOfDay? initialAvailableTime;

  static Future<ProviderFilterResult?> show(
    BuildContext context, {
    required Set<String> initialSpecialties,
    required List<String> availableSpecialties,
    required double initialMinPrice,
    required double initialMaxPrice,
    required double initialMinRating,
    required double priceCeiling,
    bool ratingFilterAvailable = true,
    DateTime? initialAvailableDate,
    TimeOfDay? initialAvailableTime,
  }) => showModalBottomSheet<ProviderFilterResult>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ProviderFiltersBottomSheet(
          initialSpecialties: initialSpecialties,
          availableSpecialties: availableSpecialties,
          initialMinPrice: initialMinPrice,
          initialMaxPrice: initialMaxPrice,
          initialMinRating: initialMinRating,
          priceCeiling: priceCeiling,
          ratingFilterAvailable: ratingFilterAvailable,
          initialAvailableDate: initialAvailableDate,
          initialAvailableTime: initialAvailableTime,
        ),
      );

  @override
  State<ProviderFiltersBottomSheet> createState() =>
      _ProviderFiltersBottomSheetState();
}

class _ProviderFiltersBottomSheetState
    extends State<ProviderFiltersBottomSheet> {
  late Set<String> _specialties;
  late TextEditingController _minController;
  late TextEditingController _maxController;
  late double _rating;
  DateTime? _availableDate;
  TimeOfDay? _availableTime;

  double get _ceiling => widget.priceCeiling <= 0 ? 1000 : widget.priceCeiling;

  @override
  void initState() {
    super.initState();
    _specialties = {...widget.initialSpecialties};
    _rating = widget.initialMinRating;
    _availableDate = widget.initialAvailableDate;
    _availableTime = widget.initialAvailableTime;
    _minController = TextEditingController(
      text: widget.initialMinPrice.round().toString(),
    );
    _maxController = TextEditingController(
      text: widget.initialMaxPrice.round().toString(),
    );
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  void _reset() => setState(() {
        _specialties.clear();
        _rating = 0;
        _availableDate = null;
        _availableTime = null;
        _minController.text = '0';
        _maxController.text = _ceiling.round().toString();
      });

  void _apply() {
    final min = double.tryParse(_minController.text.trim());
    final max = double.tryParse(_maxController.text.trim());
    if (min == null || max == null || min < 0 || max < min || max > _ceiling) {
      PatientSnackBar.show(context, message: 'Enter a valid price range to apply these filters.', type: PatientSnackBarType.error);
      return;
    }
    Navigator.pop(
      context,
      ProviderFilterResult(
        specialties: Set.unmodifiable(_specialties),
        minPrice: min,
        maxPrice: max,
        minRating: _rating,
        availableDate: _availableDate,
        availableTime: _availableTime,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final specialties = widget.availableSpecialties.toSet().toList()..sort();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .88,
        ),
        decoration: const BoxDecoration(
          color: PatientUiTheme.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38, height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6E2E2),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 14, 15),
                child: Row(
                  children: [
                    Container(
                      width: 42, height: 42,
                      decoration: BoxDecoration(
                        color: PatientUiTheme.softPrimary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.tune_rounded,
                          color: PatientUiTheme.primary, size: 21),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Filter providers', style: TextStyle(
                          color: PatientUiTheme.text, fontSize: 18,
                          fontWeight: FontWeight.w800,
                        )),
                        SizedBox(height: 3),
                        Text('Find the right care for you', style: TextStyle(
                          color: PatientUiTheme.muted, fontSize: 11,
                        )),
                      ],
                    )),
                    TextButton(
                      onPressed: _reset,
                      style: TextButton.styleFrom(
                        foregroundColor: PatientUiTheme.primary,
                        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      child: const Text('Reset all'),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      color: PatientUiTheme.muted,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: PatientUiTheme.border),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    _sectionTitle('Specialty', 'Choose one or more specialties'),
                    const SizedBox(height: 12),
                    if (specialties.isEmpty)
                      const Text('No specialties available',
                          style: TextStyle(color: PatientUiTheme.muted))
                    else
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: specialties.map((item) {
                          final selected = _specialties.contains(item);
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 170),
                            decoration: BoxDecoration(
                              color: selected ? PatientUiTheme.primary : Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: selected ? PatientUiTheme.primary : PatientUiTheme.border,
                              ),
                              boxShadow: selected ? [BoxShadow(
                                color: PatientUiTheme.primary.withOpacity(.16),
                                blurRadius: 9, offset: const Offset(0, 3),
                              )] : const [],
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: () => setState(() {
                                if (selected) { _specialties.remove(item); }
                                else { _specialties.add(item); }
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(selected ? Icons.check_circle_rounded : Icons.medical_services_outlined,
                                    size: 15, color: selected ? Colors.white : PatientUiTheme.primary),
                                  const SizedBox(width: 7),
                                  Text(item, style: TextStyle(
                                    color: selected ? Colors.white : PatientUiTheme.text,
                                    fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                  )),
                                ]),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 24),
                    _sectionTitle('Available date & time', 'Show providers available around your preferred visit time'),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _selectionTile(
                        icon: Icons.calendar_month_rounded,
                        title: _availableDate == null ? 'Choose date' :
                          '${_availableDate!.day}/${_availableDate!.month}/${_availableDate!.year}',
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _availableDate ?? DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (picked != null) setState(() => _availableDate = picked);
                        },
                      )),
                      const SizedBox(width: 10),
                      Expanded(child: _selectionTile(
                        icon: Icons.access_time_rounded,
                        title: _availableTime == null ? 'Choose time' : _availableTime!.format(context),
                        onTap: () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: _availableTime ?? TimeOfDay.now(),
                          );
                          if (picked != null) setState(() => _availableTime = picked);
                        },
                      )),
                    ]),
                    if (_availableDate != null || _availableTime != null)
                      Align(alignment: Alignment.centerRight, child: TextButton.icon(
                        onPressed: () => setState(() { _availableDate = null; _availableTime = null; }),
                        icon: const Icon(Icons.close_rounded, size: 14),
                        label: const Text('Clear availability'),
                      )),
                    const SizedBox(height: 24),
                    const SizedBox(height: 24),
                    _sectionTitle('Price range', 'Set your preferred consultation fee'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _priceField('Minimum price', _minController)),
                        const SizedBox(width: 12),
                        Expanded(child: _priceField('Maximum price', _maxController)),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('Minimum rating', widget.ratingFilterAvailable ? 'Only show providers with this rating or higher' : 'Rating data is not included in the current API response'),
                    const SizedBox(height: 12),
                    Row(
                      children: [0.0, 4.0, 4.5, 4.8].map((value) {
                        final label = value == 0 ? 'Any' : '${value.toStringAsFixed(1)}+';
                        final selected = _rating == value;
                        return Expanded(child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: !widget.ratingFilterAvailable && value > 0 ? null : () => setState(() => _rating = value),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            height: 43,
                            decoration: BoxDecoration(
                              color: selected ? PatientUiTheme.softPrimary : (widget.ratingFilterAvailable || value == 0 ? Colors.white : const Color(0xFFF3F5F5)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: selected
                                  ? PatientUiTheme.primary.withOpacity(.5)
                                  : PatientUiTheme.border),
                            ),
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              if (value > 0) ...[
                                Icon(Icons.star_rounded, size: 15,
                                  color: selected ? PatientUiTheme.warning : const Color(0xFFB7C2C2)),
                                const SizedBox(width: 3),
                              ],
                              Text(label, style: TextStyle(
                                color: selected ? PatientUiTheme.primaryDark : PatientUiTheme.text,
                                fontSize: 10, fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                              )),
                            ]),
                          ),
                        ));
                      }).toList(),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 13, 20, 18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: const Border(top: BorderSide(color: PatientUiTheme.border)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(.035), blurRadius: 14, offset: const Offset(0, -4))],
                ),
                child: SafeArea(top: false, child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _apply,
                    style: FilledButton.styleFrom(
                      backgroundColor: PatientUiTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [Text('Apply filters', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                        SizedBox(width: 8), Icon(Icons.arrow_forward_rounded, size: 17)],
                    ),
                  ),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectionTile({required IconData icon, required String title, required VoidCallback onTap}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: PatientUiTheme.border),
          ),
          child: Row(children: [
            Icon(icon, color: PatientUiTheme.primary, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: PatientUiTheme.text, fontSize: 11, fontWeight: FontWeight.w700))),
            const Icon(Icons.keyboard_arrow_down_rounded, color: PatientUiTheme.muted, size: 18),
          ]),
        ),
      );

  Widget _priceField(String label, TextEditingController controller) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(
            color: PatientUiTheme.muted,
            fontSize: 11,
          )),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            decoration: InputDecoration(
              prefixText: 'EGP ',
              prefixStyle: const TextStyle(color: PatientUiTheme.muted, fontSize: 10, fontWeight: FontWeight.w600),
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: const BorderSide(color: PatientUiTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: const BorderSide(color: PatientUiTheme.border),
              ),
            ),
          ),
        ],
      );

  Widget _sectionTitle(String title, String subtitle) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: PatientUiTheme.text, fontSize: 14, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(subtitle, style: const TextStyle(color: PatientUiTheme.muted, fontSize: 10)),
        ],
      );
}
