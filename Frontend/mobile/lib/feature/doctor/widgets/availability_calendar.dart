import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// تقويم شهري بتختاري منه الأيام (الأيام اللي فاتت متعطلة)
class AvailabilityCalendar extends StatefulWidget {
  const AvailabilityCalendar({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  final Set<DateTime> selected;
  final ValueChanged<DateTime> onToggle;

  @override
  State<AvailabilityCalendar> createState() => _AvailabilityCalendarState();
}

class _AvailabilityCalendarState extends State<AvailabilityCalendar> {
  late DateTime _month;

  static const _names = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month);
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final leading = DateTime(_month.year, _month.month, 1).weekday - 1;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = ((leading + daysInMonth) / 7).ceil() * 7;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.dashBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left, color: AppColors.dashAccent),
              ),
              Expanded(
                child: Text(
                  '${_names[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dashTitle,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _shift(1),
                icon:
                    const Icon(Icons.chevron_right, color: AppColors.dashAccent),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final d in _weekdays)
                Expanded(
                  child: Center(
                    child: Text(d,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.dashText)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < cells ~/ 7; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(child: _cell(row * 7 + col - leading + 1, daysInMonth, today)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(int day, int daysInMonth, DateTime today) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 42);

    final date = DateTime(_month.year, _month.month, day);
    final isPast = date.isBefore(today);
    final isToday = date == today;
    final isSelected = widget.selected.contains(date);

    return GestureDetector(
      onTap: isPast ? null : () => widget.onToggle(date),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 42,
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? AppColors.dashAccent : Colors.transparent,
            ),
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 12,
                fontWeight: isToday || isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? Colors.white
                    : isToday
                        ? AppColors.dashAccent
                        : isPast
                            ? AppColors.dashNavLabel
                            : AppColors.dashTitle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
