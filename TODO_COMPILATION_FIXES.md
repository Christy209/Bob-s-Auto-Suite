# Compilation Fixes - flutter analyze (463 issues)

## Status: [0/18] ⏳

### Phase 1: Blocking Compilation Errors [0/3]
- [ ] 1. Fix TestExecutionSummary.copyWith (lib/core/models/test_execution_summary.dart)  
- [ ] 2. Fix folder_tree.dart null safety (lines 3950,3965) 
- [ ] 3. Validate test_execution_service.dart after copyWith fix

### Phase 2: Reports Module [0/5]  
- [ ] 4. Create lib/core/models/execution_summary.dart (NEW)
- [ ] 5. Create lib/core/services/project_service.dart (NEW)
- [ ] 6. Fix lib/reports/services/report_aggregator.dart
- [ ] 7. Fix lib/reports/project_reports_screen.dart 
- [ ] 8. Fix lib/reports/global_reports_screen.dart

### Phase 3: Allure & Services [0/3]
- [ ] 9. Create lib/execution/services/allure_service.dart (NEW)
- [ ] 10. Fix lib/execution/models/allure_report_panel.dart
- [ ] 11. Fix lib/shared/theme/allure_report_panel.dart

### Phase 4: Deprecations & Polish [0/7]
- [ ] 12. Replace withOpacity → withValues() (folder_tree.dart + 20+ files)
- [ ] 13. Fix Radio groupValue deprecations 
- [ ] 14. Remove unused imports (console_screen.dart, etc.)
- [ ] 15. Fix createEclipseProjectFiles param
- [ ] 16. Fix RunConfiguration model references
- [ ] 17. Clean up folder_tree.dart unused fields/methods
- [ ] 18. Final flutter analyze --watch

**Next Command**: `flutter analyze` after each phase

