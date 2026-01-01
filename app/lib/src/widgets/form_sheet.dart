import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../ledger/models.dart';

/// Layout for every bottom-sheet form.
///
/// The fields scroll; the main action stays pinned below them and above
/// the keyboard, so Save is reachable on small screens and with large text.
class FormSheetLayout extends StatelessWidget {
  const FormSheetLayout({
    super.key,
    required this.children,
    required this.action,
  });

  final List<Widget> children;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: RaSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              RaSpace.lg,
              RaSpace.md,
              RaSpace.lg,
              RaSpace.lg,
            ),
            child: action,
          ),
        ],
      ),
    );
  }
}

/// A full-width primary button at least 56 dp tall that grows with text.
class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(56),
      padding: const EdgeInsets.symmetric(
        horizontal: RaSpace.lg,
        vertical: RaSpace.md,
      ),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );
}

/// Error text shown in a form after a failed save.
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: RaSpace.sm),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}

/// Turns any save failure into text for the owner.
///
/// [LedgerException] carries a rule the owner can act on. Anything else
/// (SQLite errors, full storage, a closed database) gets one safe message:
/// the transaction rolled back, so nothing was recorded.
String saveFailureMessage(Object error) {
  if (error is LedgerException) return error.message;
  _logSaveFailure(error);
  return 'Could not save on this phone. Nothing was recorded. '
      'Check that the phone has free storage, then try again.';
}

/// Logs only the error's type. Messages can contain names, notes or
/// amounts, so they are never printed.
void _logSaveFailure(Object error) {
  debugPrint('RemindAm: save failed (${error.runtimeType})');
}
