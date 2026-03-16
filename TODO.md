# TODO Implementation Plan & Progress

## Current Status (from analysis):
- **Folder Tree (`lib/projects/folder_tree.dart`)**: ✅ **Builds and runs successfully** (per TODO.md). 82 lints remaining (non-blocking).
- **Active Terminals**: `flutter run` live - app functional.
- **Key Files Analyzed**: folder_tree.dart (complete), all TODO.md files.

## Approved Plan Steps (breakdown for TODO.md tracking):

### Priority 1: Clean folder_tree.dart lints (82 issues)
- [ ] Fix `use_build_context_synchronously` (~20): Add `if (!mounted) return;`
- [ ] Fix deprecated APIs (withOpacity → opacity, etc.)
- [ ] Remove unused fields/methods
- Run: `flutter analyze` → **0 issues target**

### Priority 2: Complete Drag & Drop (per TODO_DRAG_DROP.md)
- [ ] Add DropTarget to all ExpansionTile widgets
- [ ] LongPressDraggable on files/folders/packages
- [ ] Ctrl=copy logic, project bounds validation
- Test: Drag files between folders/resources

### Priority 3: Folder Tree UI Polish (per FOLDER_TREE_FIX.md)
- [ ] Fix resource folder naming/hierarchy display
- [ ] Add 'Create File' to all folder context menus

### Priority 4: Other Quick Wins
- [ ] `lib/projects/project_reports_screen.dart`: Add summary/graph/logs
- [ ] `lib/core/utils/file_system_utils.dart`: Add login assertions

## Follow-up Commands (run after each major step):
```
dart format lib/projects/
flutter analyze
flutter run -d windows
```

## Completion Criteria:
- `flutter analyze`: 0 issues
- Full DnD working (files/folders/resources)
- All folder context menus complete
- UI fixes applied
- Updated TODO files
- `attempt_completion`

