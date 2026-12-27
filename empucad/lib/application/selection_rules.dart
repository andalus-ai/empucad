import '../domain/entities/document.dart';

/// Rules for what "select all" and friends mean.
abstract final class SelectionRules {
  /// Every top-level node that is not hidden. Locked nodes are included (they show up in the status bar as
  /// locked and are skipped by editing commands), because leaving them out would silently change what
  /// "everything" means; hidden ones are left out because you cannot see them to know they are selected.
  static Set<String> selectAll(Document doc) => {for (final n in doc.roots) if (!n.hidden) n.id};
}
