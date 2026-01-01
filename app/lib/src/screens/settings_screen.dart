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
          const _SectionHeader('Shop'),
          ListTile(
            title: Text(shop?.name ?? ''),
            subtitle: shop?.phone == null ? null : Text(shop!.phone!),
            trailing: const Icon(Icons.edit_outlined),
            onTap: shop == null ? null : () => showShopForm(context, shop),
          ),
          const _SectionHeader('Your records'),
          const ListTile(
            leading: Icon(Icons.smartphone),
            title: Text(
              'Saved on this phone. Cloud backup isn’t available yet.',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.lock_clock_outlined),
            title: const Text('Owner account, backup and export'),
            subtitle: Text('Coming later', style: TextStyle(color: c.inkMuted)),
          ),
          const _SectionHeader('Diagnostics'),
          ExpansionTile(
            title: const Text('Details for support'),
            subtitle: Text(
              'App version $_version',
              style: TextStyle(color: c.inkMuted),
            ),
            children: [
              _DetailRow('App version', _version),
              _DetailRow('Platform', defaultTargetPlatform.name),
              _DetailRow('Navigation', widget.navStyle.description),
              _DetailRow('Changes recorded for future sync', '$pending'),
            ],
          ),
          const SizedBox(height: RaSpace.listEnd),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        RaSpace.lg,
        RaSpace.xl,
        RaSpace.lg,
        RaSpace.xs,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: LedgerColors.of(context).inkMuted,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    title: Text(label),
    subtitle: SelectableText(value),
  );
}
