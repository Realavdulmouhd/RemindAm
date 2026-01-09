import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../backup/book_file.dart';
import '../backup/book_io.dart';
import '../backup/csv_export.dart';
import '../backup/restore_review.dart';
import '../design/tokens.dart';
import '../format/lagos_time.dart';
import '../money/kobo.dart';
import '../providers.dart';
import '../widgets/form_sheet.dart';

String _fileStem(BookFile book) {
  final t = toLagos(
    DateTime.fromMillisecondsSinceEpoch(book.exportedAt, isUtc: true),
  );
  String two(int n) => n.toString().padLeft(2, '0');
  return 'remindam-${t.year}-${two(t.month)}-${two(t.day)}-${two(t.hour)}${two(t.minute)}';
}

/// Export: explains what the files are and that they are not encrypted,
/// then hands them to the system share sheet.
Future<void> showExportSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _ExportSheet(),
    );

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet();

  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _export({required bool csv}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final book = await readBook(ref.read(ledgerDbProvider));
      if (book == null) {
        throw const BookFileException('There is no book to export yet.');
      }
      final stem = _fileStem(book);
      final files = csv
          ? () {
              final c = bookToCsv(book);
              return {
                '$stem-entries.csv': c.entries,
                '$stem-customers.csv': c.customers,
              };
            }()
          : {'$stem.remindam.json': book.encode()};
      await ref
          .read(backupPlatformProvider)
          .shareFiles(files, subject: 'RemindAm book: ${book.shop.name}');
      if (mounted) Navigator.of(context).pop();
    } on BookFileException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error =
              'Could not prepare the export. Nothing was shared. (${e.runtimeType})',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    return FormSheetLayout(
      action: SaveButton(
        label: 'Share book file',
        onPressed: _busy ? null : () => _export(csv: false),
      ),
      children: [
        Text('Export your book', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: RaSpace.md),
        const Text(
          'The book file holds every customer and entry. Keep it somewhere private, such as your own '
          'Google Drive or email. You can restore your book from it on this phone or a new one.',
        ),
        const SizedBox(height: RaSpace.md),
        _Notice(
          icon: Icons.lock_open,
          text:
              'Export files are not encrypted. Anyone who gets them can read customer names, phone '
              'numbers, notes and balances.',
        ),
        const SizedBox(height: RaSpace.md),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(RaSpace.touch),
          ),
          onPressed: _busy ? null : () => _export(csv: true),
          icon: const Icon(Icons.table_chart_outlined),
          label: const Text('Share spreadsheet (CSV)'),
        ),
        const SizedBox(height: RaSpace.xs),
        Text(
          'CSV is for spreadsheets. It cannot restore a book.',
          style: TextStyle(color: c.inkMuted, fontSize: 13),
        ),
        if (_error != null) FormError(_error!),
      ],
    );
  }
}

/// Restore: pick a file, check all of it, show what will change, and only
/// replace the book after an explicit confirmation.
Future<void> startRestore(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final BookFile file;
  try {
    final bytes = await ref.read(backupPlatformProvider).pickBookFile();
    if (bytes == null) return;
    file = BookFile.parse(bytes);
  } on BookFileException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return;
  }
  final current = await readBook(ref.read(ledgerDbProvider));
  final review = RestoreReview.compare(file: file, current: current);
  if (review.identical) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('This file matches your book. Nothing to restore.'),
      ),
    );
    return;
  }
  if (!context.mounted) return;
  final restored = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (_) => RestoreSheet(review: review),
  );
  if (restored == true) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Book restored. You can undo this in Settings.'),
      ),
    );
  }
}

class RestoreSheet extends ConsumerStatefulWidget {
  const RestoreSheet({super.key, required this.review});
  final RestoreReview review;

  @override
  ConsumerState<RestoreSheet> createState() => _RestoreSheetState();
}

class _RestoreSheetState extends ConsumerState<RestoreSheet> {
  bool _understood = false;
  bool _busy = false;
  String? _error;

  bool get _needsConfirmation => widget.review.hasCurrentBook;

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(ledgerDbProvider.notifier).restore(widget.review.file);
      if (mounted) Navigator.of(context).pop(true);
    } on BookFileException catch (e) {
      if (mounted) {
        setState(
          () => _error = '${e.message} Your current book has not changed.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error =
              'Could not restore. Your current book has not changed. (${e.runtimeType})',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final f = r.file;
    final c = LedgerColors.of(context);
    final exported = formatLagosDateTime(
      DateTime.fromMillisecondsSinceEpoch(f.exportedAt, isUtc: true),
    );
    return FormSheetLayout(
      action: SaveButton(
        label: r.hasCurrentBook ? 'Replace my book' : 'Restore this book',
        onPressed: _busy || (_needsConfirmation && !_understood)
            ? null
            : _restore,
      ),
      children: [
        Text('Restore a book', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: RaSpace.md),
        _Fact('Shop', f.shop.name),
        _Fact('Saved', exported),
        _Fact('Customers', '${f.customers.length}'),
        _Fact('Entries', '${f.entries.length}'),
        _Fact('Total owed to the shop', formatKobo(f.owedToShopKobo)),
        const SizedBox(height: RaSpace.md),
        if (r.differentBook)
          _Notice(
            icon: Icons.swap_horiz,
            text:
                'This file is a different book from "${r.currentShopName}". Restoring replaces that book. '
                'The two books are not combined.',
          ),
        if (r.entriesOnlyInCurrent > 0)
          _Notice(
            icon: Icons.history,
            text:
                '${r.entriesOnlyInCurrent} ${r.entriesOnlyInCurrent == 1 ? 'entry' : 'entries'} on this phone '
                '${r.entriesOnlyInCurrent == 1 ? 'is' : 'are'} not in this file and will leave your book.',
          ),
        if (r.hasCurrentBook) ...[
          const SizedBox(height: RaSpace.sm),
          Text(
            'Your current book is kept on this phone as a copy. Settings → Undo last restore puts it back.',
            style: TextStyle(color: c.inkMuted),
          ),
          CheckboxListTile(
            value: _understood,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: _busy
                ? null
                : (v) => setState(() => _understood = v ?? false),
            title: const Text(
              'I understand this replaces the book on this phone.',
            ),
          ),
        ],
        if (_error != null) FormError(_error!),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Wrap(
      spacing: RaSpace.sm,
      children: [
        Text(
          '$label:',
          style: TextStyle(color: LedgerColors.of(context).inkMuted),
        ),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontFeatures: tabular,
          ),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = LedgerColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: RaSpace.sm),
      padding: const EdgeInsets.all(RaSpace.md),
      decoration: BoxDecoration(
        border: Border.all(color: c.rule),
        borderRadius: BorderRadius.circular(RaRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: c.inkMuted),
          const SizedBox(width: RaSpace.sm),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Settings row action: confirm, then put back the pre-restore book.
Future<void> confirmUndoRestore(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Undo last restore?'),
      content: const Text(
        'This puts back the book you had before the last restore. The restored book is kept as a copy.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Undo restore'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await ref.read(ledgerDbProvider.notifier).undoRestore();
    messenger.showSnackBar(
      const SnackBar(content: Text('Your previous book is back.')),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Could not undo the restore. (${e.runtimeType})')),
    );
  }
}
