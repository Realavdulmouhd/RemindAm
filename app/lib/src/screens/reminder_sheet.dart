import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';
import '../providers.dart';
import '../reminders/phone_number.dart';
import '../reminders/reminder_message.dart';
import '../widgets/form_sheet.dart';
import 'customer_form_sheet.dart';

/// Opens a URL outside the app. Returns false if nothing could open it.
/// Tests replace it.
final externalUrlOpenerProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

Future<void> showReminderSheet(BuildContext context, CustomerSummary customer) {
  final messenger = ScaffoldMessenger.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => ReminderSheet(customer: customer),
  ).then((msg) {
    if (msg != null) messenger.showSnackBar(SnackBar(content: Text(msg)));
  });
}

/// The owner reads and edits the message, then opens WhatsApp to send it.
/// Nothing is sent automatically, and the app only records that WhatsApp
/// was opened.
class ReminderSheet extends ConsumerStatefulWidget {
  const ReminderSheet({super.key, required this.customer, this.now});
  final CustomerSummary customer;

  /// For tests; defaults to the current time.
  final DateTime? now;

  @override
  ConsumerState<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends ConsumerState<ReminderSheet> {
  late final TextEditingController _message;
  late final bool _linkLeftOut;
  bool _opening = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final shop = ref.read(shopProvider).value;
    // Include the statement link only when the cloud copy is complete for
    // this customer; otherwise the website would show an older balance.
    final url = ref.read(statementUrlProvider(widget.customer.id)).value;
    final unsynced =
        ref.read(hasUnsyncedProvider(widget.customer.id)).value ?? true;
    _linkLeftOut = url != null && unsynced;
    final status = ref.read(syncControllerProvider);
    _message = TextEditingController(
      text: draftReminder(
        customerName: widget.customer.name,
        shopName: shop?.name ?? 'your shop',
        balanceKobo: widget.customer.balanceKobo,
        asOf: widget.now ?? DateTime.now(),
        statement: url != null && !unsynced
            ? StatementLink(
                url: url,
                updatedAt: status.lastSyncedAt ?? DateTime.now(),
              )
            : null,
      ),
    );
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _open(String phone) async {
    setState(() {
      _opening = true;
      _error = null;
    });
    final opened = await ref.read(externalUrlOpenerProvider)(
      whatsAppUri(phone, _message.text.trim()),
    );
    if (!mounted) return;
    if (opened) {
      await ref
          .read(ledgerRepositoryProvider)
          .logReminderOpened(widget.customer.id, widget.customer.balanceKobo);
      if (mounted) {
        Navigator.of(context)
            .pop('WhatsApp opened. Send the message there if it looks right.');
      }
    } else {
      setState(() {
        _opening = false;
        _error = 'WhatsApp could not be opened on this phone. You can copy the message and send it another way.';
      });
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _message.text.trim()));
    if (mounted) Navigator.of(context).pop('Message copied.');
  }

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    final customer =
        ref.watch(customerProvider(widget.customer.id)).value ??
        widget.customer;
    final phone = normalisePhoneForWhatsApp(customer.phone);
    final kind = reminderKindFor(customer.balanceKobo);

    final Widget action;
    if (customer.phone == null || customer.phone!.trim().isEmpty) {
      action = SaveButton(
        label: 'Add a phone number',
        onPressed: () => showCustomerForm(context, existing: customer),
      );
    } else if (phone == null) {
      action = SaveButton(
        label: 'Fix the phone number',
        onPressed: () => showCustomerForm(context, existing: customer),
      );
    } else {
      action = SaveButton(
        label: 'Open WhatsApp',
        onPressed: _opening ? null : () => _open(phone),
      );
    }

    return FormSheetLayout(
      action: action,
      children: [
        Text(
          'Remind ${customer.name}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: RaSpace.sm),
        if (customer.phone == null || customer.phone!.trim().isEmpty)
          Text(
            'This customer has no phone number yet.',
            style: TextStyle(color: c.inkMuted),
          )
        else if (phone == null)
          Text(
            '"${customer.phone}" does not look like a WhatsApp number. Use a Nigerian mobile number '
            'such as 0803 123 4567, or +country code for other countries.',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          )
        else
          Text('To $phone on WhatsApp', style: TextStyle(color: c.inkMuted)),
        if (kind == ReminderKind.settled)
          Padding(
            padding: const EdgeInsets.only(top: RaSpace.sm),
            child: Text(
              'This account is settled. You do not need to send a reminder.',
              style: TextStyle(color: c.inkMuted),
            ),
          ),
        if (_linkLeftOut)
          Padding(
            padding: const EdgeInsets.only(top: RaSpace.sm),
            child: Text(
              'The statement link is left out because some records are not synced yet.',
              style: TextStyle(color: c.inkMuted),
            ),
          ),
        const SizedBox(height: RaSpace.lg),
        TextField(
          controller: _message,
          minLines: 4,
          maxLines: 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Message',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: RaSpace.sm),
        Text(
          'You send the message yourself in WhatsApp. RemindAm does not send it or know whether it was read.',
          style: TextStyle(color: c.inkMuted, fontSize: 13),
        ),
        TextButton.icon(
          onPressed: _copy,
          icon: const Icon(Icons.copy),
          label: const Text('Copy message instead'),
        ),
        if (_error != null) FormError(_error!),
      ],
    );
  }
}
