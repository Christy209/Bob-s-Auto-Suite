# Java-Side Implementation Guide: Headless Mode Integration (UPDATED)

## Overview

This guide provides the recommended implementation for integrating headless mode detection in your project's test base class. The error you're seeing (`NoSuchMethodError: 'java.lang.String Base.DriverManager.getProperty(java.lang.String)'`) indicates that the HeadlessDriverManager needs to be in the same package as your project's DriverManager.

---

## Step 1: Copy HeadlessDriverManager to Your Project

The HeadlessDriverManager must be in the **same package** as your project's DriverManager.

### File Location
```
YourProject/
├── src/
│   ���── main/
│       └── java/
│           └── Base/
│               ├── DriverManager.java (your original - UNTOUCHED)
│               ├── HeadlessDriverManager.java (copy from AutoSuite)
│               └── BaseTest.java (updated with mode detection)
```

### Copy Command
```bash
# Copy HeadlessDriverManager from AutoSuite to your project
cp AutoSuite/HeadlessDriverManager.java YourProject/src/main/java/Base/
```

### Important Notes
- ✅ HeadlessDriverManager is in `package Base;`
- ✅ Uses same `getProperty()` method pattern
- ✅ Uses same `Resource/config.properties` path
- ✅ Uses same `stabilize()` and helper methods
- ✅ Follows exact same structure as project's DriverManager

---

## Step 2: Update Your Project's BaseTest.java

### Current Pattern (Typical Project)
```java
package Base;

import org.openqa.selenium.WebDriver;

public class BaseTest {
    protected static WebDriver driver;
    
    @BeforeMethod
    public void setUp() {
        driver = DriverManager.getDriver();
    }
    
    @AfterMethod
    public void tearDown() {
        DriverManager.quitDriver();
    }
}
```

### Recommended Pattern (With Headless Support)
```java
package Base;

import org.openqa.selenium.WebDriver;
import org.testng.annotations.BeforeMethod;
import org.testng.annotations.AfterMethod;

public class BaseTest {
    protected static WebDriver driver;
    private static final String DRIVER_MANAGER_PROPERTY = "driverManager";
    private static final String HEADLESS_MODE = "headless";
    private static final String PROJECT_MODE = "project";
    
    /**
     * Determines which DriverManager to use based on system property.
     * 
     * System Property: driverManager
     * - "headless" → Use HeadlessDriverManager (for headless execution)
     * - "project" or not set → Use project's DriverManager (default)
     * 
     * This property is set by AutoSuite via Maven:
     * mvn test -DdriverManager=headless -Dbrowser=edge
     */
    @BeforeMethod
    public void setUp() {
        String driverManagerMode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        logExecutionMode(driverManagerMode);
        
        if (HEADLESS_MODE.equals(driverManagerMode)) {
            // Use AutoSuite's HeadlessDriverManager for headless execution
            driver = HeadlessDriverManager.getDriver();
            System.out.println("✅ Using HeadlessDriverManager for test execution");
        } else {
            // Use project's DriverManager for normal execution
            driver = DriverManager.getDriver();
            System.out.println("✅ Using Project DriverManager for test execution");
        }
    }
    
    @AfterMethod
    public void tearDown() {
        String driverManagerMode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        if (HEADLESS_MODE.equals(driverManagerMode)) {
            HeadlessDriverManager.quitDriver();
        } else {
            DriverManager.quitDriver();
        }
    }
    
    /**
     * Logs the current execution mode and configuration for debugging.
     */
    private void logExecutionMode(String driverManagerMode) {
        System.out.println("═══════════════════════════════════════════════════════════");
        System.out.println("TEST EXECUTION CONFIGURATION");
        System.out.println("═══════════════════════════════════════════════════════════");
        System.out.println("Driver Manager Mode: " + driverManagerMode);
        System.out.println("Execution Mode: " + System.getProperty("executionMode", "normal"));
        System.out.println("Browser: " + System.getProperty("browser", "edge"));
        System.out.println("Parallel: " + System.getProperty("parallel", "false"));
        System.out.println("Thread Count: " + System.getProperty("threadCount", "1"));
        System.out.println("═══════════════════════════════════════════════════════════");
    }
}
```

---

## Step 2: Ensure HeadlessDriverManager is Accessible

### Option A: Copy to Project (Recommended for Isolation)
```
YourProject/
├── src/
│   └── main/
│       └── java/
│           └── Base/
│               ├── DriverManager.java (project's original)
│               ├── HeadlessDriverManager.java (copy from AutoSuite)
│               └── BaseTest.java (updated)
```

**Copy Command**:
```bash
cp AutoSuite/HeadlessDriverManager.java YourProject/src/main/java/Base/
```

### Option B: Reference from AutoSuite (Shared Library)
If you want to keep a single copy in AutoSuite:

1. Add AutoSuite JAR to project's Maven dependencies
2. Import: `import Base.HeadlessDriverManager;`

**pom.xml**:
```xml
<dependency>
    <groupId>com.autosuite</groupId>
    <artifactId>autosuite-drivers</artifactId>
    <version>1.0.0</version>
</dependency>
```

---

## Step 3: Update pom.xml (If Using Shared Library)

```xml
<project>
    <modelVersion>4.0.0</modelVersion>
    <groupId>com.yourcompany</groupId>
    <artifactId>your-project</artifactId>
    <version>1.0.0</version>
    
    <dependencies>
        <!-- Selenium -->
        <dependency>
            <groupId>org.seleniumhq.selenium</groupId>
            <artifactId>selenium-java</artifactId>
            <version>4.41.0</version>
        </dependency>
        
        <!-- WebDriverManager -->
        <dependency>
            <groupId>io.github.bonigarcia</groupId>
            <artifactId>webdrivermanager</artifactId>
            <version>5.6.2</version>
        </dependency>
        
        <!-- TestNG -->
        <dependency>
            <groupId>org.testng</groupId>
            <artifactId>testng</artifactId>
            <version>7.8.1</version>
            <scope>test</scope>
        </dependency>
        
        <!-- AutoSuite Drivers (Optional - if using shared library) -->
        <dependency>
            <groupId>com.autosuite</groupId>
            <artifactId>autosuite-drivers</artifactId>
            <version>1.0.0</version>
        </dependency>
    </dependencies>
    
    <build>
        <plugins>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-surefire-plugin</artifactId>
                <version>3.0.0</version>
                <configuration>
                    <!-- Allow system properties to be passed -->
                    <systemPropertyVariables>
                        <driverManager>${driverManager}</driverManager>
                        <executionMode>${executionMode}</executionMode>
                        <browser>${browser}</browser>
                    </systemPropertyVariables>
                </configuration>
            </plugin>
        </plugins>
    </build>
</project>
```

---

## Step 4: Test the Integration

### Test 1: Normal Mode (Project DriverManager)
```bash
cd YourProject
mvn test -DdriverManager=project
```

**Expected Output**:
```
═══════════════════════════════════════════════════════════
TEST EXECUTION CONFIGURATION
═══════════════════════════════════════════════════════════
Driver Manager Mode: project
Execution Mode: normal
Browser: edge
Parallel: false
Thread Count: 1
═══════════════════════════════════════════════════════════
✅ Using Project DriverManager for test execution
```

### Test 2: Headless Mode (HeadlessDriverManager)
```bash
cd YourProject
mvn test -DdriverManager=headless -Dbrowser=edge
```

**Expected Output**:
```
═══════════════════════════════════════════════════════════
TEST EXECUTION CONFIGURATION
═══════════════════════════════════════════════════════════
Driver Manager Mode: headless
Execution Mode: headless
Browser: edge
Parallel: false
Thread Count: 1
═══════════════════════════════════════════════════════════
✅ Using HeadlessDriverManager for test execution
=======================================
HeadlessDriverManager Initialization
Browser: edge
Mode: HEADLESS
=======================================
✅ Headless WebDriver initialized successfully
```

### Test 3: From AutoSuite UI
1. Open AutoSuite app
2. Select project
3. Click "Run Tests"
4. Select "Headless" mode
5. Choose browser (e.g., Edge)
6. Click "Run"

**Expected Flow**:
- AutoSuite starts ExecutionConfigServer
- Sets config: `{mode: "headless", browser: "edge"}`
- Runs Maven with: `-DdriverManager=headless -Dbrowser=edge`
- Project's BaseTest detects headless mode
- Uses HeadlessDriverManager instead of project's DriverManager
- Tests execute without UI

---

## Step 5: Verify Project DriverManager is Untouched

### Checklist
- [ ] Project's `DriverManager.java` has **no modifications**
- [ ] Project's `DriverManager.java` is **never called** during headless execution
- [ ] Project's `DriverManager.java` is **still used** during normal execution
- [ ] No imports of `HeadlessDriverManager` in project's `DriverManager.java`
- [ ] No conditional logic in project's `DriverManager.java` for headless mode

### Verification Command
```bash
# Check that project DriverManager is unchanged
git diff src/main/java/Base/DriverManager.java

# Should show: no changes (or only your original changes)
```

---

## Step 6: Handle Edge Cases

### Case 1: Property Not Set (Default Behavior)
```java
String driverManagerMode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
// If property not set, defaults to "project" mode
```

### Case 2: Invalid Property Value
```java
@BeforeMethod
public void setUp() {
    String driverManagerMode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
    
    if (!HEADLESS_MODE.equals(driverManagerMode) && !PROJECT_MODE.equals(driverManagerMode)) {
        System.out.println("⚠️ Unknown driverManager mode: " + driverManagerMode);
        System.out.println("Defaulting to PROJECT mode");
        driverManagerMode = PROJECT_MODE;
    }
    
    // ... rest of setup
}
```

### Case 3: HeadlessDriverManager Not Available
```java
@BeforeMethod
public void setUp() {
    String driverManagerMode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
    
    try {
        if (HEADLESS_MODE.equals(driverManagerMode)) {
            driver = HeadlessDriverManager.getDriver();
        } else {
            driver = DriverManager.getDriver();
        }
    } catch (ClassNotFoundException e) {
        System.out.println("⚠️ HeadlessDriverManager not found, falling back to project DriverManager");
        driver = DriverManager.getDriver();
    }
}
```

---

## Step 7: Documentation for Your Team

### README.md Addition
```markdown
## Execution Modes

### Normal Mode (Default)
Runs tests with UI visible using the project's DriverManager.

```bash
mvn test
# or explicitly
mvn test -DdriverManager=project
```

### Headless Mode
Runs tests without UI using AutoSuite's HeadlessDriverManager.

```bash
mvn test -DdriverManager=headless -Dbrowser=edge
```

### From AutoSuite App
1. Open AutoSuite
2. Select project
3. Click "Run Tests"
4. Choose "Headless" mode
5. Select browser
6. Click "Run"

### System Properties

| Property | Values | Default | Purpose |
|----------|--------|---------|---------|
| `driverManager` | `headless`, `project` | `project` | Which DriverManager to use |
| `executionMode` | `headless`, `normal` | `normal` | Execution mode |
| `browser` | `chrome`, `edge`, `firefox` | `edge` | Browser selection |

### Important Notes

- ✅ Project's DriverManager is **never modified**
- ✅ Headless mode uses separate HeadlessDriverManager
- ✅ Normal mode uses project's DriverManager
- ✅ No cross-contamination between modes
```

---

## Troubleshooting

### Issue: "HeadlessDriverManager not found"
**Solution**: Ensure HeadlessDriverManager.java is in `src/main/java/Base/`

### Issue: Tests still use project DriverManager in headless mode
**Solution**: Check that BaseTest.java has the mode detection logic

### Issue: Property not being passed to Maven
**Solution**: Verify pom.xml has `<systemPropertyVariables>` configuration

### Issue: Headless mode is slower than expected
**Solution**: Check that `--headless=new` flag is being used (not old `--headless`)

---

## Summary

By following this guide, you ensure:

✅ **Project DriverManager Protection**: Never modified, only used in normal mode  
✅ **Clean Separation**: Headless mode uses dedicated HeadlessDriverManager  
✅ **Flexible Configuration**: Easy switching between modes via system properties  
✅ **Backward Compatibility**: Default behavior unchanged (normal mode)  
✅ **AutoSuite Integration**: Seamless execution from AutoSuite UI  

---

**Implementation Time**: ~30 minutes  
**Risk Level**: Low (only adds conditional logic, no modifications to existing code)  
**Testing Required**: 2-3 test runs (normal mode, headless mode, from AutoSuite)

