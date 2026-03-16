# REST API Implementation - Quick Start Checklist

## Phase 1: Java Files (Java Team)

### ExecutionConfigServer.java
- [ ] Located at: `c:\desktopapp\ExecutionConfigServer.java`
- [ ] Contains: REST API endpoints (POST/GET /api/executionMode, /api/health)
- [ ] Uses: Java built-in HttpServer (no dependencies needed)
- [ ] Compile:
  ```bash
  cd c:\desktopapp
  javac ExecutionConfigServer.java
  ```
- [ ] Verify class created: `ExecutionConfigServer.class` exists
- [ ] Create JAR:
  ```bash
  jar cf ExecutionConfigServer.jar config/ExecutionConfigServer.class
  ```
- [ ] Copy JAR to: `c:\desktopapp\ExecutionConfigServer.jar`

### DriverManager.java (UPDATE)
- [ ] Located at: `c:\desktopapp\DriverManager_API_VERSION.java` (reference implementation)
- [ ] Replace your existing `src/main/java/Base/DriverManager.java` with this version
- [ ] Key changes:
  - Reads execution mode from `http://localhost:8080/api/executionMode`
  - Applies headless Chrome options if mode == "headless"
  - Fallback to "normal" mode if API unreachable
- [ ] Compile with existing project:
  ```bash
  mvn clean compile
  # Should compile without errors
  ```
- [ ] Manual verification (API):
  ```bash
  # In one terminal, have Dart app running (or manual server start)
  java -jar ExecutionConfigServer.jar
  
  # In another terminal, test API call
  curl -X GET http://localhost:8080/api/executionMode
  # Should return: {"mode":"normal"}
  
  curl -X POST http://localhost:8080/api/executionMode ^
    -H "Content-Type: application/json" ^
    -d "{\"mode\":\"headless\"}"
  # Should return: {"success":true,"mode":"headless"}
  ```

## Phase 2: Dart Files (Already Implemented)

### New Service: ExecutionConfigService
- [x] Located at: `c:\desktopapp\lib\services\execution_config_service.dart`
- [x] Features:
  - Auto-discovers and starts Java API server
  - Sets execution mode via HTTP API
  - Health checks with automatic retries
  - Graceful fallback if server unavailable
- [x] Automatically called by MavenRunner

### Updated: MavenRunner
- [x] Located at: `c:\desktopapp\lib\services\maven_runner.dart`
- [x] Changes:
  - Imports ExecutionConfigService
  - Calls `setExecutionMode()` before running Maven
  - Async setup (doesn't block Maven start)
  - Added `cleanup()` method

### Verify Dart Changes
- [ ] In IDE, check for compile errors: `flutter pub get`
- [ ] In `pubspec.yaml`, verify `http` dependency is added:
  ```yaml
  dependencies:
    http: ^1.1.0
  ```
- [ ] No compilation errors in Dart code

## Phase 3: Integration Testing

### Test 1: Manual Server Start
```bash
# Terminal 1: Start server
cd c:\desktopapp
java -jar ExecutionConfigServer.jar

# Terminal 2: Test API
curl -X POST http://localhost:8080/api/executionMode ^
  -H "Content-Type: application/json" ^
  -d "{\"mode\":\"headless\"}"

# Terminal 3: Verify response
curl -X GET http://localhost:8080/api/executionMode
```

**Expected Result:**
```
API Response: {"mode":"headless"}
```

### Test 2: Dart Auto-Start
- [ ] Run Flutter app
- [ ] Select "Headless" execution mode
- [ ] Check console output:
  ```
  ✅ Execution mode set to: HEADLESS
  ```
- [ ] Verify no errors about missing JAR

### Test 3: Headless Chrome Test
- [ ] Run headless mode from Flutter app
- [ ] Observe:
  - [ ] No Chrome browser window appears
  - [ ] Tests still run and complete
  - [ ] Console shows: `[HEADLESS MODE] Browser will NOT appear`
  - [ ] Test passes normally
- [ ] Check timing: Headless should be faster than normal

### Test 4: Normal Mode Test
- [ ] Run normal mode from Flutter app
- [ ] Observe:
  - [ ] Chrome browser window appears
  - [ ] Tests run visibly
  - [ ] Console shows: `[NORMAL MODE] Browser WILL appear`
- [ ] Compare to headless

### Test 5: Mode Switching
- [ ] Run headless mode → verify no browser
- [ ] Immediately run normal mode → verify browser appears
- [ ] Verify proper mode switching without restart

### Test 6: Error Handling
- [ ] Kill server (in task manager)
- [ ] Try to run headless mode
- [ ] Verify:
  - [ ] Dart automatically restarts server
  - [ ] Tests still complete successfully
  - [ ] Console shows retry attempts

## Phase 4: Deployment

### Before Release
- [ ] All tests pass in both modes
- [ ] No memory leaks (server can run for hours)
- [ ] Server properly stops on app exit
- [ ] No port conflicts on common machines

### Deployment Steps
1. [ ] Include `ExecutionConfigServer.jar` in app bundle
2. [ ] Document JAR location in user manual
3. [ ] Add entry in README about execution modes
4. [ ] Version this implementation (v1.0 REST API)

### CI/CD Integration
- [ ] Server starts automatically in CI environment
- [ ] No manual server startup needed
- [ ] Headless mode runs in CI (no GUI needed)
- [ ] Results consistent between local and CI

## Troubleshooting Guide

### Issue: JAR not found
**Fix:**
- Verify: `dir c:\desktopapp\ExecutionConfigServer.jar`
- Update path in `execution_config_service.dart` if needed
- Ensure JAR is readable: `java -jar ExecutionConfigServer.jar` works manually

### Issue: Port 8080 in use
**Fix:**
- Find what's using port: `netstat -ano | findstr 8080`
- Kill process or change port in both Java and Dart files
- Ensure firewall allows localhost:8080

### Issue: Chrome still pops up in headless mode
**Fix:**
- Verify console shows: `✅ Configuring Chrome for HEADLESS mode`
- Check Chrome version: `chrome://version` should be recent
- Verify ChromeDriver matches Chrome version
- Try manual test:
  ```bash
  mvn test -DexecutionMode=headless
  ```

### Issue: DriverManager can't reach API
**Fix:**
- Verify server is running:
  ```bash
  curl http://localhost:8080/api/health
  ```
- Check logs for connection errors
- Ensure API URL matches in both DriverManager and ExecutionConfigService

### Issue: Tests fail with different results
**Fix:**
- Verify same mode is being used for both runs
- Check headless rendering vs normal (CSS/JavaScript differences)
- Ensure window size is set in headless (use `--window-size=1920,1080`)

## Rollback Plan

If issues arise:
1. Use original config: `src/main/java/Base/DriverManager.java`
2. Revert MavenRunner: Remove ExecutionConfigService calls
3. Switch back to JVM arguments: `mvn test -Dheadless=true`
4. No user-facing changes needed

## Success Criteria

✅ **Implementation is successful when:**
- [ ] Dart app auto-starts Java API server
- [ ] User selects "Headless" in UI
- [ ] API receives POST /api/executionMode with JSON
- [ ] Chrome launches in headless mode (NO browser window)
- [ ] Tests run and complete successfully
- [ ] Switch to "Normal" shows browser window
- [ ] No file manipulation or `.disabled` files
- [ ] Server stops when app exits
- [ ] Works offline (fallback to normal mode)
- [ ] No additional user setup required

## Documentation

- [x] REST_API_INTEGRATION_GUIDE.md - Full technical guide
- [x] This quick start checklist
- [x] Code comments in ExecutionConfigService
- [x] Code comments in DriverManager
- [x] Code comments in MavenRunner

---

**Estimated Time:**
- Java compilation: 5 minutes
- Testing: 10-15 minutes
- Deployment: 5 minutes
- **Total: ~30 minutes**

**Status:** Ready for implementation
