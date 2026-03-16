# Drag & Drop Implementation Progress

## Completed (from previous TODO)
- Project list import DnD ✅
- desktop_drop package ✅
- Resources Excel DnD/validation ✅

## Remaining Steps
### 1. State & Utils ✅
- [x] Add DnD state vars (_dragEvent, _dragSourcePath, _isDraggingOver)
- [ ] Add `_handleGeneralDrop()` for any folder
- [ ] Add visual highlight util

### 2. Drop Zones
- [ ] Wrap all ExpansionTile/ListTile in DragTarget<XFiles>
- [ ] Implement onDragEnter/Leave (highlight), onAccept (drop logic)

### 3. Drag Handles
- [ ] LongPressDraggable on files/folders/packages

### 4. Resources Restriction
- [ ] Excel UI popup only if `isTopLevelResourceFolder`

### 5. Polish & Test
- [ ] Modifier keys: Ctrl=copy
- [ ] Path validation (project bounds)
- [ ] Error handling/Snackbars
- [ ] Update this TODO with progress
- [ ] Test all cases
