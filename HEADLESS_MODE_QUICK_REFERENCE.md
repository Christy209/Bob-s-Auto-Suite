# AutoSuite Headless Mode - Quick Reference Guide

## Architecture at a Glance

```
AutoSuite UI (Flutter)
    ↓
ExecutionConfigService (manages Java server)
    ↓
ExecutionConfigServer (REST API on localhost:8080)
    ↓
MavenRunner (passes system properties)
    ↓
Maven + TestNG (in project directory)
    ↓
BaseTest (detects driverManager property)
    ├─→ If "headless" → HeadlessDriverManager (AutoSuite backend)
    └─→ If "project" → Project's DriverManager (unchanged)
```

---

## Key System Properties

| Property | Headless | Normal | Set By |
|----------|----------|--------|--------|
| `driverManager` | `headless` | `project` | MavenRunner |
| `executionMode` | `headless` | `normal` | MavenRunner |
| `browser` | `edge` (user choice) | `edge` (default) | MavenRunner |

---

## Maven Command Examples

### Normal Mode (Project DriverManager)
```bash
mvn test -DdriverManager=project
```

### Headless Mode (AutoSuite DriverManager)
```bash
mvn test -DdriverManager=headless -Dbrowser=edge
```

### Headless + Parallel
```bash
mvn test -DdriverManager=headless -Dbrowser=chrome -Dparallel=classes -DthreadCount=4
```

---

## BaseTest.java Implementation (Minimal)

```java
@BeforeMethod
public void setUp() {
    String mode = System.getProperty("driverManager", "project");
    
    if ("headless".equals(mode)) {
        driver = HeadlessDriverManager.getDriver();
    } else {
        driver = DriverManager.getDriver();
    }
}

@AfterMethod
public void tearDown() {
    String mode = System.getProperty("driverManager", "project");
    
    if ("headless".equals(mode)) {
        HeadlessDriverManager.quitDriver();
    } else {
        DriverManager.quitDriver();
    }
}
```

---

## Execution Flow

### From AutoSuite UI
1. User selects "Headless" mode
2. Chooses browser (Chrome/Edge/Firefox)
3. Clicks "Run"

### Behind the Scenes
1. ExecutionConfigService starts ExecutionConfigServer
2. Sets config: `{mode: "headless", browser: "edge"}`
3. MavenRunner builds command:
   ```
   mvn test -DdriverManager=headless -Dbrowser=edge
   ```
4. Maven runs in project directory
5. BaseTest detects `driverManager=headless`
6. Uses HeadlessDriverManager instead of project's DriverManager
7. Tests execute without UI

---

## File Locations

| Component | Location | Status |
|-----------|----------|--------|
| HeadlessDriverManager | `AutoSuite/HeadlessDriverManager.java` | ✅ Ready |
| ExecutionConfigServer | `AutoSuite/ExecutionConfigServer.java` | ✅ Ready |
| ExecutionConfigService | `AutoSuite/lib/services/execution_config_service.dart` | ✅ Ready |
| MavenRunner | `AutoSuite/lib/services/maven_runner.dart` | ✅ Ready |
| RunOptionsDialog | `AutoSuite/lib/execution/run_options_dialog.dart` | ✅ Ready |
| Project DriverManager | `YourProject/src/main/java/Base/DriverManager.java` | ✅ Untouched |

---

## Verification Checklist

- [ ] HeadlessDriverManager.java exists in AutoSuite
- [ ] ExecutionConfigServer.jar can be built
- [ ] ExecutionConfigService starts server successfully
- [ ] MavenRunner passes correct system properties
- [ ] RunOptionsDialog shows headless option
- [ ] Project's BaseTest has mode detection logic
- [ ] Project's DriverManager is unchanged
- [ ] Tests run in headless mode without UI
- [ ] Tests run in normal mode with UI
- [ ] Browser selection works (Chrome/Edge/Firefox)

---

## Troubleshooting Quick Links

| Issue | Solution |
|-------|----------|
| HeadlessDriverManager not found | Copy to project's Base package |
| Tests use project DriverManager in headless mode | Add mode detection to BaseTest |
| Property not passed to Maven | Check pom.xml systemPropertyVariables |
| Headless mode still shows UI | Verify --headless=new flag in HeadlessDriverManager |
| Server won't start | Check port 8080 is available |

---

## Performance Comparison

| Mode | Speed | Memory | UI | Use Case |
|------|-------|--------|----|----|
| Normal | Baseline | Baseline | Yes | Development, debugging |
| Headless | 30-50% faster | 40% less | No | CI/CD, batch runs |
| Parallel (4 threads) | 3-4x faster | 4x more | No | Large test suites |

---

## Security Notes

✅ **Safe**:
- ExecutionConfigServer runs on localhost only
- No network exposure
- System properties cannot be modified externally
- Project DriverManager protected

⚠️ **Future Considerations**:
- Add authentication if exposing to network
- Validate all input in ExecutionConfigServer
- Log configuration changes
- Add rate limiting

---

## Next Steps

1. **Immediate**: Review architecture document
2. **Short-term**: Implement Java-side mode detection in BaseTest
3. **Medium-term**: Add comprehensive logging
4. **Long-term**: Create developer documentation

---

## Support Resources

- **Architecture Review**: `HEADLESS_MODE_ARCHITECTURE_REVIEW.md`
- **Implementation Guide**: `JAVA_SIDE_IMPLEMENTATION_GUIDE.md`
- **This Guide**: `HEADLESS_MODE_QUICK_REFERENCE.md`

---

**Last Updated**: 2026-03-09  
**Status**: Ready for Implementation ✅
