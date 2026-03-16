**PLAN FOR FIXING FLUTTER BUILD ERRORS IN folder_tree.dart**

**Summary of Errors (from build log):**
```
lib/projects/folder_tree.dart(2186,39): error GCE9B3B0F: String starting with ' must end with '.
lib/projects/folder_tree.dart(2184,39): error G297C951C: Can't find ')' to match '('.
lib/projects/folder_tree.dart(2069,19): error G297C951C: Can't find ')' to match '('.
lib/projects/folder_tree.dart(2883,31): error G297C951C: Can't find ')' to match '('.
lib/projects/folder_tree.dart(2263,19): error GC6690633: No named parameter with the name 'child'.
lib/projects/folder_tree.dart(2815,11): error G67247B7E: Expected ';' after this.
... (syntax cascade)
```

**Root Causes Identified:**
1. **Line ~2069-2186 (MenuBar SubmenuButton)**: Malformed `SubmenuButton` for "Convert Line Delimiters To"
   - Duplicate malformed `leadingIcon`/`child` blocks
   - Broken string literal: `"Windows (CRLF)\n                        ),"` 
   - Unclosed parentheses causing parser confusion

2. **Line ~2263**: Invalid `child` parameter in `LongPressDraggable` or similar widget

3. **Line ~2815-2883**: Malformed `CallbackShortcuts` bindings
   - Missing commas between `SingleActivator` entries
   - Unclosed braces/parens in key bindings list

**Files to Edit:**
1. `lib/projects/folder_tree.dart` (primary - 100% match to errors)

**Detailed Fix Plan:**

**Fix 1: MenuBar SubmenuButton (lines ~2069-2186)**
```
OLD (broken):
                    const SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: null,
                          child: Text('Windows (CRLF)'),
                        ),
                        MenuItemButton(
                          onPressed: null,
                          child: Text('
                        ),
                      ],
                      leadingIcon: Icon(
                        Icons.swap_horiz,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Convert Line Delimiters To'),
                        ),
                      ],
                      leadingIcon: Icon(
                        Icons.swap_horiz,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Convert Line Delimiters To'),
                    ),

NEW (fixed):
                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: null,
                          child: const Text('Windows (CRLF)'),
                        ),
                        MenuItemButton(
                          onPressed: null,
                          child: const Text('Unix (LF)'),
                        ),
                      ],
                      leadingIcon: const Icon(
                        Icons.swap_horiz,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: const Text('Convert Line Delimiters To'),
                    ),
```

**Fix 2: LongPressDraggable child param (~2263)**
```
OLD:
childWhenDragging: Opacity(
  child: _buildFileTileBase(...),
),

NEW:
childWhenDragging: Opacity(
  opacity: 0.5,
  child: _buildFileTileBase(...),
),
```

**Fix 3: CallbackShortcuts bindings (~2815+)**
- Add missing commas between all `SingleActivator` entries
- Ensure bindings Map closes properly: `},`
- Remove RawKeyboardListener wrapper if conflicting (move to fixed.dart pattern)

**Dependent Files to Edit:**
- None (isolated to folder_tree.dart)

**Follow-up Steps:**
1. Apply fixes using `edit_file` with exact string replacements
2. Run `flutter clean && flutter pub get`
3. Test `flutter run -d windows`
4. Create TODO_FOLDER_TREE_FIX_PROGRESS.md to track

**Ready to proceed? Confirm or suggest changes.**

