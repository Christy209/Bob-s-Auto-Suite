# Folder Tree Display Fix - TODO

## Issues to Fix:
1. Folder name showing as "Resource" instead of proper hierarchy (src/main/resources)
2. Missing context menu options (Create File, Create Folder, Delete) on folders
3. Ensure proper nested folder structure display

## Implementation Steps:

### Step 1: Fix _resourceSection method
- [ ] Update title to show "resources" (not "Resource") 
- [ ] Show full relative path for nested folders (e.g., "src/main/resources")

### Step 2: Add Create File option to context menus
- [ ] Add "Create File" option to resource folder context menu
- [ ] Add "Create File" option to package section context menu  
- [ ] Add "Create File" option to generic folder context menu

### Step 3: Verify context menu options
- [ ] Verify all folders have Create Folder option
- [ ] Verify all folders have Delete option

### Step 4: Test the implementation
- [ ] Verify folder hierarchy displays correctly
- [ ] Verify context menus work properly
- [ ] Verify file creation works in selected directories

