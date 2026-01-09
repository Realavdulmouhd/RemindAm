import 'book_file.dart';

/// What a restore would do, worked out before anything changes.
class RestoreReview {
  RestoreReview._({
    required this.file,
    required this.hasCurrentBook,
    required this.identical,
    required this.differentBook,
    required this.currentShopName,
    required this.entriesOnlyInCurrent,
  });

  factory RestoreReview.compare({required BookFile file, BookFile? current}) {
    if (current == null) {
      return RestoreReview._(
        file: file,
        hasCurrentBook: false,
        identical: false,
        differentBook: false,
        currentShopName: null,
        entriesOnlyInCurrent: 0,
      );
    }
    final fileIds = {for (final e in file.entries) e.id};
    return RestoreReview._(
      file: file,
      hasCurrentBook: true,
      identical: current.contentSha256 == file.contentSha256,
      differentBook: current.shop.id != file.shop.id,
      currentShopName: current.shop.name,
      entriesOnlyInCurrent: current.entries
          .where((e) => !fileIds.contains(e.id))
          .length,
    );
  }

  final BookFile file;
  final bool hasCurrentBook;

  /// The file holds exactly the current book. Nothing to do.
  final bool identical;

  /// The file belongs to another shop book. A restore replaces, never merges.
  final bool differentBook;
  final String? currentShopName;

  /// Entries on this phone that the file does not have. They leave the
  /// active book but stay in the pre-restore copy.
  final int entriesOnlyInCurrent;
}
