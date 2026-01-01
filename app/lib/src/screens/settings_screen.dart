import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../design/tokens.dart';
import '../providers.dart';
import '../shell/nav_bar.dart';
import 'shop_form_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, required this.navStyle});
  final NavStyle navStyle;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String _version = '…';

  @override
  void initState() {
    super.initState();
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
  }

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final shop = ref.watch(shopProvider).value;
    final pending = ref.watch(pendingCountProvider).value ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        children: [
          ListTile(
            title: const Text('Shop'),
            subtitle: Text(
              [shop?.name, shop?.phone].whereType<String>().join(' · '),
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: shop == null ? null : () => showShopForm(context, shop),
          ),
          const Divider(),
          ListTile(
            title: const Text('Where your records are'),
            subtitle: Text(
              'Saved on this phone only. Cloud sync and backup are not built yet. '
              '$pending change${pending == 1 ? '' : 's'} will upload once sync exists.',
            ),
          ),
          ListTile(
            title: const Text('Owner account, backup, export'),
            subtitle: Text(
              'Not available yet',
              style: TextStyle(color: c.inkMuted),
            ),
          ),
          const Divider(),
          ListTile(title: const Text('App version'), subtitle: Text(_version)),
          ListTile(
            title: const Text('Platform'),
            subtitle: Text(defaultTargetPlatform.name),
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
