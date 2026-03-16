# Quick Fix: NoSuchMethodError - HeadlessDriverManager Setup

## The Error You're Seeing

```
ERROR: java.lang.NoSuchMethodError: 'java.lang.String Base.DriverManager.getProperty(java.lang.String)'
at Utilities.Login1.First(Login1.java:19)
```

## Root Cause

The HeadlessDriverManager is not in the same package as your project's DriverManager, so it cannot access the `getProperty()` method.

---

## Quick Fix (3 Steps)

### Step 1: Copy HeadlessDriverManager to Your Project

```bash
# Navigate to your project directory
cd C:\Finacle_1\InwardDocumentaryCredit

# Copy HeadlessDriverManager from AutoSuite
cp C:\AutoSuite\HeadlessDriverManager.java src\main\java\Base\
```

**Verify**: Check that the file exists at:
```
C:\Finacle_1\InwardDocumentaryCredit\src\main\java\Base\HeadlessDriverManager.java
```

### Step 2: Update Your BaseTest.java

Replace your current BaseTest.java with this:

```java
package Base;

import org.openqa.selenium.WebDriver;
import org.testng.annotations.BeforeMethod;
import org.testng.annotations.AfterMethod;

public class BaseTest {
    protected static WebDriver driver;
    
    @BeforeMethod
    public void setUp() {
        String driverManagerMode = System.getProperty("driverManager", "project");
        
        if ("headless".equals(driverManagerMode)) {
            driver = HeadlessDriverManager.getDriver();
            System.out.println("✅ Using HeadlessDriverManager");
        } else {
            driver = DriverManager.getDriver();
            System.out.println("✅ Using Project DriverManager");
        }
    }
    
    @AfterMethod
    public void tearDown() {
        String driverManagerMode = System.getProperty("driverManager", "project");
        
        if ("headless".equals(driverManagerMode)) {
            HeadlessDriverManager.quitDriver();
        } else {
            DriverManager.quitDriver();
        }
    }
}
```

### Step 3: Rebuild and Test

```bash
# Clean and rebuild
mvn clean compile

# Test normal mode (should work as before)
mvn test -DdriverManager=project

# Test headless mode (new)
mvn test -DdriverManager=headless -Dbrowser=edge
```

---

## Verification Checklist

- [ ] HeadlessDriverManager.java is in `src/main/java/Base/`
- [ ] HeadlessDriverManager.java has `package Base;` at the top
- [ ] BaseTest.java has mode detection logic
- [ ] pom.xml has systemPropertyVariables in maven-surefire-plugin
- [ ] `mvn clean compile` runs without errors
- [ ] Normal mode tests pass: `mvn test -DdriverManager=project`
- [ ] Headless mode tests pass: `mvn test -DdriverManager=headless -Dbrowser=edge`

---

## Expected Output

### Normal Mode
```
═══════════════════════════════════════════════════════════
TEST EXECUTION CONFIGURATION
═══════════════════════════════════════════════════════════
Driver Manager Mode: project
Execution Mode: normal
Browser: edge
═══════════════════════════════════════════════════════════
✅ Using Project DriverManager
```

### Headless Mode
```
═══════════════════════════════════════════════════════════
TEST EXECUTION CONFIGURATION
═════════════════════════════════════════════��═════════════
Driver Manager Mode: headless
Execution Mode: headless
Browser: edge
═══════════════════════════════════════════════════════════
✅ Using HeadlessDriverManager
=======================================
AUTO SUITE IDE HEADLESS DRIVER ACTIVE
Browser: edge
Mode: HEADLESS
=======================================
✅ Headless WebDriver initialized successfully
```

---

## If You Still Get Errors

### Error: "HeadlessDriverManager cannot be resolved"
**Fix**: 
1. Verify file is in `src/main/java/Base/`
2. Run: `mvn clean compile`
3. Refresh IDE (F5 in Eclipse, Ctrl+Shift+O in IntelliJ)

### Error: "getProperty() method not found"
**Fix**:
1. Verify HeadlessDriverManager has `package Base;`
2. Verify it's in the same directory as DriverManager.java
3. Run: `mvn clean compile`

### Error: "Tests still fail in headless mode"
**Fix**:
1. Check that `-DdriverManager=headless` is being passed
2. Verify pom.xml has systemPropertyVariables
3. Check logs for "AUTO SUITE IDE HEADLESS DRIVER ACTIVE"

---

## Next Steps

1. ✅ Copy HeadlessDriverManager.java
2. ✅ Update BaseTest.java
3. ✅ Run `mvn clean compile`
4. ✅ Test both modes
5. ✅ Deploy to AutoSuite

---

**Time to Fix**: ~5 minutes  
**Difficulty**: Easy  
**Risk**: None (no changes to existing code)

