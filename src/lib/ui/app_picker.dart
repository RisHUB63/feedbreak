import 'package:flutter/material.dart';

import '../native.dart';

class AppPicker extends StatefulWidget {
  final Set<String> exclude;
  const AppPicker({super.key, this.exclude = const {}});

  @override
  State<AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<AppPicker> {
  List<InstalledApp>? _apps;
  String _q = '';

  @override
  void initState() {
    super.initState();
    Native.installedApps().then((a) {
      a = a.where((x) => !widget.exclude.contains(x.pkg)).toList()
        ..sort((x, y) => x.label.toLowerCase().compareTo(y.label.toLowerCase()));
      if (mounted) setState(() => _apps = a);
    });
  }

  @override
  Widget build(BuildContext context) {
    final apps = _apps;
    final shown = apps?.where((a) => a.label.toLowerCase().contains(_q.toLowerCase())).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Add an app')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SearchBar(
            hintText: 'Search apps',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (v) => setState(() => _q = v),
          ),
        ),
        Expanded(
          child: shown == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) => ListTile(
                    leading: CircleAvatar(child: Text(shown[i].label.characters.first.toUpperCase())),
                    title: Text(shown[i].label),
                    onTap: () => Navigator.pop(context, shown[i]),
                  ),
                ),
        ),
      ]),
    );
  }
}
