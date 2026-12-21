import 'package:flutter/material.dart';

import '../models.dart';

class WhenResult {
  final Block? block;
  final bool remove;
  const WhenResult.save(this.block) : remove = false;
  const WhenResult.remove()
      : block = null,
        remove = true;
}

/// Bottom sheet: when should this block apply?
Future<WhenResult?> showWhenSheet(BuildContext context,
    {required String title, required Block initial, bool removable = false}) {
  return showModalBottomSheet<WhenResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _WhenSheet(title: title, initial: initial, removable: removable),
  );
}

class _WhenSheet extends StatefulWidget {
  final String title;
  final Block initial;
  final bool removable;
  const _WhenSheet({required this.title, required this.initial, required this.removable});

  @override
  State<_WhenSheet> createState() => _WhenSheetState();
}

class _WhenSheetState extends State<_WhenSheet> {
  late String _mode = widget.initial.mode;
  late final Set<int> _days = {...widget.initial.days};
  late TimeOfDay _start = _tod(widget.initial.startMin);
  late TimeOfDay _end = _tod(widget.initial.endMin);

  static TimeOfDay _tod(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60);
  static int _min(TimeOfDay t) => t.hour * 60 + t.minute;

  Future<void> _pick(bool start) async {
    final t = await showTimePicker(context: context, initialTime: start ? _start : _end);
    if (t != null) setState(() => start ? _start = t : _end = t);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final valid = _mode != 'schedule' || _days.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: t.titleLarge),
          const SizedBox(height: 4),
          Text('When should this be blocked?', style: t.bodyMedium),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'always', label: Text('Always'), icon: Icon(Icons.all_inclusive)),
              ButtonSegment(value: 'schedule', label: Text('Schedule'), icon: Icon(Icons.schedule)),
              ButtonSegment(value: 'focus', label: Text('Focus'), icon: Icon(Icons.center_focus_strong)),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 12),
          if (_mode == 'focus')
            const Text('Blocked only while a focus session is running.'),
          if (_mode == 'always') const Text('Blocked all the time until you turn it off.'),
          if (_mode == 'schedule') ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 7; i++)
                  _DayDot(
                    label: dayLetters[i],
                    on: _days.contains(i + 1),
                    onTap: () => setState(() =>
                        _days.contains(i + 1) ? _days.remove(i + 1) : _days.add(i + 1)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _TimeBox(label: 'From', time: _start, onTap: () => _pick(true))),
              const SizedBox(width: 12),
              Expanded(child: _TimeBox(label: 'Until', time: _end, onTap: () => _pick(false))),
            ]),
            if (_min(_end) <= _min(_start))
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Runs overnight, ending the next day.'),
              ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: valid
                ? () => Navigator.pop(
                      context,
                      WhenResult.save(widget.initial.copyWith(
                        enabled: true,
                        mode: _mode,
                        days: (_days.toList()..sort()),
                        startMin: _min(_start),
                        endMin: _min(_end),
                      )),
                    )
                : null,
            child: const Text('Save'),
          ),
          if (widget.removable)
            TextButton(
              onPressed: () => Navigator.pop(context, const WhenResult.remove()),
              child: const Text('Remove'),
            ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _DayDot({required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return InkResponse(
      onTap: onTap,
      child: CircleAvatar(
        radius: 20,
        backgroundColor: on ? c.primary : c.surfaceContainerHighest,
        child: Text(label, style: TextStyle(color: on ? c.onPrimary : c.onSurfaceVariant)),
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;
  const _TimeBox({required this.label, required this.time, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Column(children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          Text(time.format(context), style: Theme.of(context).textTheme.titleMedium),
        ]),
      );
}

/// Bottom sheet that picks a duration (focus session or lock).
Future<Duration?> showDurationSheet(BuildContext context,
    {required String title,
    required String subtitle,
    required Map<String, Duration> options,
    required String action,
    String? warning}) {
  return showModalBottomSheet<Duration>(
    context: context,
    showDragHandle: true,
    builder: (c) {
      var picked = options.values.elementAt(options.length > 1 ? 1 : 0);
      return StatefulBuilder(
        builder: (c, set) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(c).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(subtitle),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in options.entries)
                  ChoiceChip(
                    label: Text(e.key),
                    selected: picked == e.value,
                    onSelected: (_) => set(() => picked = e.value),
                  ),
              ]),
              if (warning != null) ...[
                const SizedBox(height: 16),
                Row(children: [
                  Icon(Icons.info_outline, size: 18, color: Theme.of(c).colorScheme.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(warning)),
                ]),
              ],
              const SizedBox(height: 20),
              FilledButton(onPressed: () => Navigator.pop(c, picked), child: Text(action)),
            ],
          ),
        ),
      );
    },
  );
}
