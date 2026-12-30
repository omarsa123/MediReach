import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/availability_draft.dart';
import '../../data/models/doctor_schedule.dart';
import '../../widgets/availability_calendar.dart';
import '../../widgets/doctor_form_field.dart';
import '../../widgets/filled_action_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/time_tile.dart';
import '../cubit/doctor_settings_cubit.dart';
import '../cubit/doctor_settings_state.dart';
import 'doctor_routes.dart';

/// لازم تتفتح من DoctorRoutes.availability (فيها BlocProvider للـ DoctorSettingsCubit)
class ManageAvailabilityView extends StatefulWidget {
  const ManageAvailabilityView({super.key});

  @override
  State<ManageAvailabilityView> createState() => _ManageAvailabilityViewState();
}

class _ManageAvailabilityViewState extends State<ManageAvailabilityView> {
  final Set<DateTime> _selected = {};
  TimeOfDay _from = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _to = const TimeOfDay(hour: 17, minute: 0);
  int _duration = 30;
  bool _repeat = true;
  String _mode = 'Online';
  int? _assignmentId;

  static const _durations = [15, 30, 45, 60];
  static const _modes = ['Online', 'InPerson', 'HomeVisit'];

  void _toggle(DateTime d) => setState(() {
        if (!_selected.remove(d)) _selected.add(d);
      });

  Future<void> _pickTime({required bool isFrom}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isFrom ? _from : _to,
    );
    if (picked == null) return;
    setState(() => isFrom ? _from = picked : _to = picked);
  }

  int _minutes(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _run(Future<String?> action) async {
    final error = await action;
    if (!mounted || error == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  Future<void> _confirmDelete(DoctorSchedule s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this schedule?'),
        content: Text('${s.dayOfWeek} · ${s.startTime} – ${s.endTime}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.dashDanger)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _run(context.read<DoctorSettingsCubit>().deleteSchedule(s.id));
    }
  }

  Future<void> _save(int assignmentId) async {
    final messenger = ScaffoldMessenger.of(context);

    if (_selected.isEmpty) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Select at least one day')));
      return;
    }
    if (_minutes(_to) <= _minutes(_from)) {
      messenger.showSnackBar(
          const SnackBar(content: Text('End time must be after start time')));
      return;
    }

    final error = await context.read<DoctorSettingsCubit>().saveAvailability(
          AvailabilityDraft(
            assignmentId: assignmentId,
            deliveryMode: _mode,
            dates: Set.of(_selected),
            from: _from,
            to: _to,
            durationMinutes: _duration,
            repeatWeekly: _repeat,
          ),
        );
    if (!mounted) return;

    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    setState(_selected.clear);
    messenger.showSnackBar(const SnackBar(content: Text('Availability saved')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: BlocBuilder<DoctorSettingsCubit, DoctorSettingsState>(
          builder: (context, state) {
            final assignments = state.assignments; // الجهات المعتمدة من الباك اند
            final assignmentId = assignments.any((a) => a.assignmentId == _assignmentId)
                ? _assignmentId
                : (assignments.isEmpty ? null : assignments.first.assignmentId);
            final loading = state.status == SettingsStatus.loading && state.schedules.isEmpty;
            final canSave = assignmentId != null && !state.saving;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    children: [
                      ScreenHeader(
                        title: 'My availability',
                        onBellTap: () => DoctorRoutes.notifications(context),
                      ),
                      const SizedBox(height: 20),
                      if (loading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else ...[
                        if (state.status == SettingsStatus.failure)
                          _Note(
                            text: state.message ?? 'Could not load your schedule',
                            actionLabel: 'Retry',
                            onAction: () =>
                                context.read<DoctorSettingsCubit>().load(),
                          )
                        else if (assignments.isEmpty)
                          const _Note(
                            text:
                                'You are not assigned to an approved organization yet, so you can’t add working hours. Ask your organization or admin to approve you.',
                          ),
                        if (state.schedules.isNotEmpty) ...[
                          const _SectionTitle('Current schedule'),
                          const SizedBox(height: 10),
                          for (final s in state.schedules)
                            _ScheduleRow(
                              schedule: s,
                              busy: state.saving,
                              onToggle: (v) => _run(
                                  context.read<DoctorSettingsCubit>().setScheduleActive(s.id, v)),
                              onDelete: () => _confirmDelete(s),
                            ),
                          const SizedBox(height: 20),
                        ],
                        const _SectionTitle('Add working days'),
                        const SizedBox(height: 12),
                        AvailabilityCalendar(selected: _selected, onToggle: _toggle),
                        const SizedBox(height: 24),
                        const _SectionTitle('Working hours'),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TimeTile(
                                label: 'From',
                                value: _from.format(context),
                                onTap: () => _pickTime(isFrom: true),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TimeTile(
                                label: 'To',
                                value: _to.format(context),
                                onTap: () => _pickTime(isFrom: false),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: _mode,
                          isExpanded: true,
                          onChanged: (v) => setState(() => _mode = v ?? _mode),
                          icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.dashMuted),
                          borderRadius: BorderRadius.circular(8),
                          style: const TextStyle(fontSize: 14, color: AppColors.dashTitle),
                          decoration: doctorFieldDecoration(
                            label: 'Consultation type',
                            hint: 'Select type',
                            icon: Icons.videocam_outlined,
                          ),
                          items: [
                            for (final m in _modes)
                              DropdownMenuItem(value: m, child: Text(DoctorSchedule.modeLabelOf(m))),
                          ],
                        ),
                        if (assignments.length > 1) ...[
                          const SizedBox(height: 16),
                          DropdownButtonFormField<int>(
                            value: assignmentId,
                            isExpanded: true,
                            onChanged: (v) => setState(() => _assignmentId = v),
                            icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.dashMuted),
                            borderRadius: BorderRadius.circular(8),
                            style: const TextStyle(fontSize: 14, color: AppColors.dashTitle),
                            decoration: doctorFieldDecoration(
                              label: 'Organization',
                              hint: 'Select organization',
                              icon: Icons.apartment_outlined,
                            ),
                            items: [
                              for (final a in assignments)
                                DropdownMenuItem(
                                  value: a.assignmentId,
                                  child: Text(a.organizationName.isEmpty
                                      ? 'Organization ${a.assignmentId}'
                                      : a.organizationName),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        DropdownButtonFormField<int>(
                          value: _duration,
                          isExpanded: true,
                          onChanged: (v) => setState(() => _duration = v ?? _duration),
                          icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.dashMuted),
                          borderRadius: BorderRadius.circular(8),
                          style: const TextStyle(fontSize: 14, color: AppColors.dashTitle),
                          decoration: doctorFieldDecoration(
                            label: 'Consultation duration',
                            hint: 'Select duration',
                            icon: Icons.timer_outlined,
                          ),
                          items: [
                            for (final d in _durations)
                              DropdownMenuItem(value: d, child: Text('$d minutes')),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Checkbox(
                              value: _repeat,
                              activeColor: AppColors.dashAccent,
                              onChanged: (v) => setState(() => _repeat = v ?? true),
                            ),
                            const Expanded(
                              child: Text(
                                'Repeat this schedule weekly',
                                style: TextStyle(fontSize: 12, color: AppColors.dashText),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: FilledActionButton(
                    label: state.saving ? 'Saving…' : 'Save availability',
                    onTap: canSave ? () => _save(assignmentId) : null,
                    backgroundColor: canSave ? AppColors.dashAccent : AppColors.dashStatBg,
                    foregroundColor: canSave ? Colors.white : AppColors.dashMuted,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.dashTitle,
        ),
      );
}

class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({
    required this.schedule,
    required this.busy,
    required this.onToggle,
    required this.onDelete,
  });

  final DoctorSchedule schedule;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = schedule;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.dashStatBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.event_available_outlined, size: 20, color: AppColors.dashAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.dayOfWeek} · ${s.startTime} – ${s.endTime}',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.dashTitle),
                ),
                const SizedBox(height: 2),
                Text(
                  [s.modeLabel, if (s.organizationName.isNotEmpty) s.organizationName].join(' · '),
                  style: const TextStyle(fontSize: 11, color: AppColors.dashText),
                ),
              ],
            ),
          ),
          Switch(
            value: s.isActive,
            activeColor: AppColors.dashAccent,
            onChanged: busy ? null : onToggle,
          ),
          IconButton(
            onPressed: busy ? null : onDelete,
            icon: const Icon(Icons.delete_outline, size: 20, color: AppColors.dashDanger),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.actionLabel, this.onAction});
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3DF),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 20, color: Color(0xFF8A5A00)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF6B4A00))),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}