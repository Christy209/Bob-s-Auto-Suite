# Multi-Select Test Cases Implementation

## Task
Update RunOptionsDialog to support selecting multiple test cases with Select All / Deselect All options

## Steps:
- [x] 1. Update RunOptions class: replace `selectedTestCase: String?` with `selectedTestCases: List<String>?`
- [x] 2. Add `_selectedTestCases` list and helper methods in `_RunOptionsDialogState`
- [x] 3. Add Select All / Deselect All buttons above the test case list
- [x] 4. Update ListView to show checkboxes for multi-selection
- [x] 5. Update the Run button logic to use the new list
- [x] 6. Update project_list_screen.dart to handle multiple test cases

