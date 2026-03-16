# TODO: Drag and Drop Implementation

## Task Summary
Implement drag-and-drop functionality for Bob's AutoSuite Flutter Windows desktop application.

## Requirements
1. Project Explorer: Support drag and drop similar to Eclipse IDE
2. Users can drag and drop a full project folder to create/import a project while keeping folder structure
3. Inside project explorer: drag and drop files, classes, packages, and folders anywhere inside the project
4. Resource folder: Allow only Excel files (.xlsx, .xls, .xlsm) with no limit
5. Show error for non-Excel files dropped into Resource folder

## Implementation Steps

### Step 1: Modify project_list_screen.dart
- [x] Add import for desktop_drop package
- [x] Add state variables for drag state
- [x] Add DragTarget widget to accept project folders
- [x] Handle dropped folders - validate and import as project
- [x] Add visual feedback for drag states (highlighting)

### Step 2: Modify folder_tree.dart
- [x] Add desktop_drop import
- [x] Add state for drag operations
- [x] Implement drag targets for folders/packages
- [x] Add Resource folder validation logic
- [x] Show error for non-Excel files in Resource folder
- [x] Implement file/folder move/copy operations

### Step 3: Testing
- [ ] Test dragging full project folder to project list
- [ ] Test dragging files within project explorer
- [ ] Test Resource folder Excel validation
- [ ] Test error message for non-Excel files

