import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../platform/storage_check.dart';
import '../shell/nav_bar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.navStyle,
    this.runChecks = true,
  });
  final NavStyle navStyle;

  /// Off in widget tests, where platform plugins are not available.
  final bool runChecks;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '…';
  String _storage = '…';

  @override
  void initState() {
    super.initState();
    if (!widget.runChecks) return;
    PackageInfo.fromPlatform().then(
      (p) => mounted
          ? setState(
              () => _version =
                  '${p.version} (${p.buildNumber}) · ${p.packageName}',
            )
          : null,
      onError: (Object e) =>
          mounted ? setState(() => _version = 'Unknown') : null,
    );
    runStorageCheck().then(
      (r) => mounted ? setState(() => _storage = r) : null,
      onError: (Object e) => mounted
          ? setState(() => _storage = 'Failed: ${e.runtimeType}')
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        children: [
          const ListTile(
            title: Text('Shop, account, backup and export'),
            subtitle: Text('Arrive in later milestones'),
          ),
          const Divider(),
          ListTile(title: const Text('App version'), subtitle: Text(_version)),
          ListTile(
            title: const Text('Platform'),
            subtitle: Text(defaultTargetPlatform.name),
          ),
          ListTile(
            title: const Text('Storage check'),
            subtitle: Text(_storage),
          ),
          ListTile(
            title: const Text('Navigation style'),
            subtitle: Text(widget.navStyle.description),
          ),
        ],
      ),
    );
  }
}
