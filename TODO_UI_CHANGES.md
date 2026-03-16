# TODO - UI Changes Implementation

## Plan Confirmed by User

### 1. create_project_dialog.dart
- ✅ No changes needed - Already has only: Project Name, Project Location, Cancel, Import, Create, Create Sample

### 2. project_list_screen.dart
- [ ] Remove DropTarget widget from the body
- [ ] Remove drag and drop related code (_isDragging, onDragDone, onDragEntered, onDragExited)
- [ ] Keep the "Import Project" button functionality

### 3. folder_tree.dart
- [ ] Remove drag and drop functionality (_handleDroppedFiles calls)
- [ ] Keep import option ONLY for "Resource" folder (where config.properties is located)
- [ ] Keep copy/cut/paste functionality for Java classes

## Implementation Steps

1. Edit project_list_screen.dart - Remove drag/drop
2. Edit folder_tree.dart - Remove drag/drop, keep Resource folder import

