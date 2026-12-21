import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../native.dart';
import 'app_picker.dart';
import 'disclosure.dart';
import 'sheets.dart';

const iosSelectionPkg = 'ios.selection';

class Home extends StatelessWidget {
  final AppState state;
  final Future<void> Function() refresh;
  const Home({super.key, required this.state, required this.refresh});

  // ---------- actions ----------

  Future<void> _save(BuildContext context, List<Block> blocks) async {
    try {
      await Native.saveBlocks(blocks);
    } on PlatformException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Could not save')));
      }
    }
    await refresh();
  }

  Future<void> _upsert(BuildContext context, Block b) {
    final list = [...state.blocks];
    final i = list.indexWhere((x) => x.id == b.id);
    i >= 0 ? list[i] = b : list.add(b);
    return _save(context, list);
  }

  Future<void> _remove(BuildContext context, String id) =>
      _save(context, state.blocks.where((b) => b.id != id).toList());

  Block _defaultBlock(String pkg, String feature, String label) =>
      Block(id: Block.idFor(pkg, feature), pkg: pkg, feature: feature, label: label);

  Future<void> _toggle(BuildContext context, String pkg, String feature, String label, bool on) {
    final b = state.block(pkg, feature) ?? _defaultBlock(pkg, feature, label);
    return _upsert(context, b.copyWith(enabled: on));
  }

  Future<void> _editWhen(BuildContext context, String pkg, String feature, String label, String title,
      {bool removable = false}) async {
    final b = state.block(pkg, feature) ?? _defaultBlock(pkg, feature, label);
    final r = await showWhenSheet(context, title: title, initial: b, removable: removable);
    if (r == null || !context.mounted) return;
    if (r.remove) {
      await _remove(context, b.id);
    } else {
      await _upsert(context, r.block!);
    }
  }

  Future<void> _startFocus(BuildContext context) async {
    final d = await showDurationSheet(
      context,
      title: 'Start a focus session',
      subtitle: 'Blocks set to "Focus" turn on until the timer ends.',
      options: const {
        '25 min': Duration(minutes: 25),
        '45 min': Duration(minutes: 45),
        '1 hour': Duration(hours: 1),
        '2 hours': Duration(hours: 2),
        '4 hours': Duration(hours: 4),
      },
      action: 'Start focusing',
    );
    if (d == null) return;
    await Native.startFocus(d);
    await refresh();
  }

  Future<void> _lock(BuildContext context) async {
    final d = await showDurationSheet(
      context,
      title: 'Lock FocusGuard',
      subtitle: "While locked, FocusGuard won't open and nothing can be turned off.",
      options: const {
        '30 min': Duration(minutes: 30),
        '1 hour': Duration(hours: 1),
        '4 hours': Duration(hours: 4),
        '12 hours': Duration(hours: 12),
        '1 day': Duration(days: 1),
        '7 days': Duration(days: 7),
      },
      action: 'Lock now',
      warning: "This can't be undone until the timer ends.",
    );
    if (d == null) return;
    await Native.startLock(d);
    await refresh();
  }

  Future<void> _addApp(BuildContext context) async {
    final taken = {...catalog.map((a) => a.pkg), ...state.blocks.map((b) => b.pkg)};
    final app = await Navigator.push<InstalledApp>(
        context, MaterialPageRoute(builder: (_) => AppPicker(exclude: taken)));
    if (app == null || !context.mounted) return;
    await _upsert(context, _defaultBlock(app.pkg, 'app', app.label));
  }

  Future<void> _iosPick(BuildContext context) async {
    final ok = await Native.requestScreenTime();
    if (!ok) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Screen Time permission is needed.')));
      }
      return;
    }
    final n = await Native.pickApps();
    if (!context.mounted) return;
    if (n > 0) {
      final b = state.block(iosSelectionPkg, 'app') ?? _defaultBlock(iosSelectionPkg, 'app', 'Selected apps');
      await _upsert(context, b.copyWith(enabled: true));
    } else {
      await refresh();
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final others = state.blocks.where((b) => b.pkg != iosSelectionPkg && !catalog.any((a) => a.pkg == b.pkg)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('FocusGuard', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Lock FocusGuard',
            icon: const Icon(Icons.lock_outline),
            onPressed: () => _lock(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (!state.isIOS && !state.serviceOn) const _ServiceOffCard(),
          _FocusCard(state: state, onStart: () => _startFocus(context), refresh: refresh),
          const _SectionLabel('What to block'),
          if (state.isIOS)
            _IosCard(state: state, onPick: () => _iosPick(context), onToggle: (on) => _toggle(context, iosSelectionPkg, 'app', 'Selected apps', on), onWhen: () => _editWhen(context, iosSelectionPkg, 'app', 'Selected apps', 'Selected apps'))
          else ...[
            for (final app in catalog)
              _AppCard(
                app: app,
                state: state,
                onToggle: (f, on) => _toggle(context, app.pkg, f.key, app.name, on),
                onWhen: (f) => _editWhen(context, app.pkg, f.key, app.name, '${app.name} · ${f.title}'),
              ),
            _OtherAppsCard(
              blocks: others,
              onAdd: () => _addApp(context),
              onToggle: (b, on) => _upsert(context, b.copyWith(enabled: on)),
              onWhen: (b) => _editWhen(context, b.pkg, 'app', b.label, b.label, removable: true),
            ),
          ],
          const _PrivacyNote(),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 6),
        child: Text(text.toUpperCase(),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                letterSpacing: 1.2, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

class _ServiceOffCard extends StatelessWidget {
  const _ServiceOffCard();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Card(
      color: c.errorContainer,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        leading: Icon(Icons.warning_amber_rounded, color: c.onErrorContainer),
        title: Text('Protection is off', style: TextStyle(color: c.onErrorContainer, fontWeight: FontWeight.w600)),
        subtitle: Text('Blocking needs the Accessibility permission.', style: TextStyle(color: c.onErrorContainer)),
        trailing: FilledButton(onPressed: () => showAccessibilityDisclosure(context), child: const Text('Turn on')),
      ),
    );
  }
}

class _FocusCard extends StatelessWidget {
  final AppState state;
  final VoidCallback onStart;
  final Future<void> Function() refresh;
  const _FocusCard({required this.state, required this.onStart, required this.refresh});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    final focusBlocks = state.blocks.where((b) => b.enabled && b.mode == 'focus').length;
    return Card(
      color: state.focusing ? c.primaryContainer : c.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(state.focusing ? Icons.center_focus_strong : Icons.self_improvement,
                  color: state.focusing ? c.onPrimaryContainer : c.primary),
              const SizedBox(width: 8),
              Text(state.focusing ? 'Focusing' : 'Ready to focus', style: t.titleMedium),
              const Spacer(),
              _StatPill(count: state.blockedToday),
            ]),
            const SizedBox(height: 12),
            if (state.focusing) ...[
              Text(countdown(state.focus),
                  style: t.displaySmall?.copyWith(
                      fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
              const SizedBox(height: 4),
              Text(focusBlocks == 0
                  ? 'Tip: set blocks to "Focus" to switch them on during sessions.'
                  : '$focusBlocks focus block${focusBlocks == 1 ? '' : 's'} on'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () async {
                  try {
                    await Native.endFocus();
                  } on PlatformException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? '')));
                    }
                  }
                  await refresh();
                },
                child: const Text('End session'),
              ),
            ] else ...[
              Text(
                state.activeCount == 0
                    ? 'Pick what to block below, then start a session.'
                    : '${state.activeCount} block${state.activeCount == 1 ? '' : 's'} set up',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Start focus session'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final int count;
  const _StatPill({required this.count});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Distractions blocked today',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.shield_outlined, size: 16, color: c.primary),
          const SizedBox(width: 4),
          Text('$count today', style: Theme.of(context).textTheme.labelMedium),
        ]),
      ),
    );
  }
}

class _AppCard extends StatelessWidget {
  final TargetApp app;
  final AppState state;
  final void Function(Feature f, bool on) onToggle;
  final void Function(Feature f) onWhen;
  const _AppCard({required this.app, required this.state, required this.onToggle, required this.onWhen});

  @override
  Widget build(BuildContext context) {
    final installed = state.installed[app.pkg] ?? false;
    final c = Theme.of(context).colorScheme;
    final wholeApp = state.block(app.pkg, 'app')?.enabled ?? false;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          leading: CircleAvatar(
            backgroundColor: app.color.withValues(alpha: installed ? 0.15 : 0.06),
            child: Icon(app.icon, color: installed ? app.color : c.outline),
          ),
          title: Text(app.name, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: installed ? null : const Text('Not installed on this phone'),
        ),
        if (installed)
          for (final f in app.features)
            _FeatureRow(
              feature: f,
              block: state.block(app.pkg, f.key),
              coveredByApp: wholeApp && f.key != 'app',
              onToggle: (on) => onToggle(f, on),
              onTap: () => onWhen(f),
            ),
        const SizedBox(height: 6),
      ]),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final Feature feature;
  final Block? block;
  final bool coveredByApp;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  const _FeatureRow({
    required this.feature,
    required this.block,
    required this.coveredByApp,
    required this.onToggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final on = block?.enabled ?? false;
    final c = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      onTap: onTap,
      leading: Icon(feature.icon, color: on ? c.primary : c.onSurfaceVariant),
      title: Text(feature.title, style: Theme.of(context).textTheme.bodyLarge),
      subtitle: Text(coveredByApp
          ? 'Covered by "Whole app"'
          : on
              ? block!.whenText
              : feature.hint),
      trailing: Switch(value: on, onChanged: onToggle),
    );
  }
}

class _OtherAppsCard extends StatelessWidget {
  final List<Block> blocks;
  final VoidCallback onAdd;
  final void Function(Block b, bool on) onToggle;
  final void Function(Block b) onWhen;
  const _OtherAppsCard({required this.blocks, required this.onAdd, required this.onToggle, required this.onWhen});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Card(
      child: Column(children: [
        ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          leading: CircleAvatar(backgroundColor: c.secondaryContainer, child: Icon(Icons.apps, color: c.onSecondaryContainer)),
          title: const Text('Other apps', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Block any app completely'),
        ),
        for (final b in blocks)
          ListTile(
            dense: true,
            onTap: () => onWhen(b),
            leading: Icon(Icons.block_rounded, color: b.enabled ? c.primary : c.onSurfaceVariant),
            title: Text(b.label, style: Theme.of(context).textTheme.bodyLarge),
            subtitle: Text(b.enabled ? b.whenText : 'Off'),
            trailing: Switch(value: b.enabled, onChanged: (on) => onToggle(b, on)),
          ),
        ListTile(
          dense: true,
          leading: Icon(Icons.add, color: c.primary),
          title: Text('Add an app', style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
          onTap: onAdd,
        ),
        const SizedBox(height: 6),
      ]),
    );
  }
}

class _IosCard extends StatelessWidget {
  final AppState state;
  final VoidCallback onPick;
  final ValueChanged<bool> onToggle;
  final VoidCallback onWhen;
  const _IosCard({required this.state, required this.onPick, required this.onToggle, required this.onWhen});

  @override
  Widget build(BuildContext context) {
    final b = state.block(iosSelectionPkg, 'app');
    final c = Theme.of(context).colorScheme;
    return Card(
      child: Column(children: [
        ListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          leading: CircleAvatar(backgroundColor: c.secondaryContainer, child: Icon(Icons.apps, color: c.onSecondaryContainer)),
          title: const Text('Apps to block', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Instagram, YouTube, Facebook or any app'),
        ),
        if (b != null)
          ListTile(
            dense: true,
            onTap: onWhen,
            leading: Icon(Icons.block_rounded, color: b.enabled ? c.primary : c.onSurfaceVariant),
            title: const Text('Selected apps'),
            subtitle: Text(b.enabled ? b.whenText : 'Off'),
            trailing: Switch(value: b.enabled, onChanged: onToggle),
          ),
        ListTile(
          dense: true,
          leading: Icon(Icons.edit_outlined, color: c.primary),
          title: Text(b == null ? 'Choose apps' : 'Change apps',
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
          onTap: onPick,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            'On iPhone, Apple only lets apps block whole apps. Blocking just Reels, Shorts or DMs is available on Android.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ]),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
        child: Text(
          'Everything stays on this phone. FocusGuard never reads your messages and has no account or servers.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
