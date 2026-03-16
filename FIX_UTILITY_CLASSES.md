# Fix: Utility Classes Calling Wrong DriverManager

## The Problem

Your utility classes (like `Login1.java`) are calling `DriverManager.getProperty()` directly:

```
java.lang.NoSuchMethodError: 'java.lang.String Base.DriverManager.getProperty(java.lang.String)'
at Utilities.Login1.First(Login1.java:19)
```

This happens because:
1. Tests use HeadlessDriverManager in headless mode
2. But utility classes still call the project's DriverManager
3. The utility classes need to use the SAME DriverManager as the test

---

## Solution: Update Utility Classes

### Step 1: Create a DriverManagerFactory

Create a new file: `src/main/java/Base/DriverManagerFactory.java`

```java
package Base;

import org.openqa.selenium.WebDriver;
import org.openqa.selenium.support.ui.WebDriverWait;

/**
 * Factory to get the correct DriverManager based on execution mode.
 * This ensures utilities use the same DriverManager as tests.
 */
public class DriverManagerFactory {
    
    private static final String DRIVER_MANAGER_PROPERTY = "driverManager";
    private static final String HEADLESS_MODE = "headless";
    private static final String PROJECT_MODE = "project";
    
    /**
     * Get the appropriate WebDriver based on execution mode.
     */
    public static WebDriver getDriver() {
        String mode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        if (HEADLESS_MODE.equals(mode)) {
            return HeadlessDriverManager.getDriver();
        } else {
            return DriverManager.getDriver();
        }
    }
    
    /**
     * Get the appropriate WebDriverWait based on execution mode.
     */
    public static WebDriverWait getWait() {
        String mode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        if (HEADLESS_MODE.equals(mode)) {
            return HeadlessDriverManager.getWait();
        } else {
            return DriverManager.getWait();
        }
    }
    
    /**
     * Get configuration property (works with both DriverManagers).
     */
    public static String getProperty(String key) {
        String mode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        if (HEADLESS_MODE.equals(mode)) {
            return HeadlessDriverManager.getProperty(key);
        } else {
            return DriverManager.getProperty(key);
        }
    }
    
    /**
     * Quit the appropriate driver based on execution mode.
     */
    public static void quitDriver() {
        String mode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        if (HEADLESS_MODE.equals(mode)) {
            HeadlessDriverManager.quitDriver();
        } else {
            DriverManager.quitDriver();
        }
    }
}
```

---

### Step 2: Update Login1.java

Replace all calls to `DriverManager.getProperty()` with `DriverManagerFactory.getProperty()`:

**Before:**
```java
package Utilities;

import Base.DriverManager;

public class Login1 {
    public static void First(String userID, String password) {
        String url = DriverManager.getProperty("url");  // ❌ WRONG
        // ... rest of code
    }
}
```

**After:**
```java
package Utilities;

import Base.DriverManagerFactory;

public class Login1 {
    public static void First(String userID, String password) {
        String url = DriverManagerFactory.getProperty("url");  // ✅ CORRECT
        // ... rest of code
    }
    
    public static void Second(String userID, String password) {
        String url = DriverManagerFactory.getProperty("url");  // ✅ CORRECT
        // ... rest of code
    }
}
```

---

### Step 3: Update All Utility Classes

Find all files that call `DriverManager.getProperty()` and replace with `DriverManagerFactory.getProperty()`:

**Search for:**
```
DriverManager.getProperty(
DriverManager.getDriver()
DriverManager.getWait()
DriverManager.quitDriver()
```

**Replace with:**
```
DriverManagerFactory.getProperty(
DriverManagerFactory.getDriver()
DriverManagerFactory.getWait()
DriverManagerFactory.quitDriver()
```

**Files to update:**
- `Utilities/Login1.java`
- Any other utility classes that use DriverManager
- Any page object classes that use DriverManager

---

### Step 4: Update BaseTest.java (Optional but Recommended)

You can also simplify BaseTest.java to use the factory:

```java
package Base;

import org.openqa.selenium.WebDriver;
import org.testng.annotations.BeforeMethod;
import org.testng.annotations.AfterMethod;

public class BaseTest {
    protected static WebDriver driver;
    
    @BeforeMethod
    public void setUp() {
        driver = DriverManagerFactory.getDriver();
        System.out.println("✅ WebDriver initialized");
    }
    
    @AfterMethod
    public void tearDown() {
        DriverManagerFactory.quitDriver();
    }
}
```

---

## Step 5: Rebuild and Test

```bash
# Clean and rebuild
mvn clean compile

# Test normal mode
mvn test -DdriverManager=project

# Test headless mode
mvn test -DdriverManager=headless -Dbrowser=edge
```

---

## Expected Output (Headless Mode)

```
AUTO SUITE IDE HEADLESS DRIVER ACTIVE
Browser: edge
Mode: HEADLESS
✅ Headless WebDriver initialized successfully
✅ WebDriver initialized
? Logging in...
? Logging out...
? Logout completed
✅ TEST PASSED
```

---

## Quick Checklist

- [ ] Create `DriverManagerFactory.java` in `src/main/java/Base/`
- [ ] Update `Login1.java` to use `DriverManagerFactory`
- [ ] Update all other utility classes
- [ ] Update `BaseTest.java` (optional)
- [ ] Run `mvn clean compile`
- [ ] Test normal mode: `mvn test -DdriverManager=project`
- [ ] Test headless mode: `mvn test -DdriverManager=headless -Dbrowser=edge`

---

## Why This Works

```
Test (BaseTest.java)
    ↓
Uses DriverManagerFactory.getDriver()
    ↓
Checks System.getProperty("driverManager")
    ├─ If "headless" → HeadlessDriverManager
    └─ If "project" → DriverManager
    ↓
Utility Classes (Login1.java)
    ↓
Also use DriverManagerFactory.getProperty()
    ↓
Gets SAME DriverManager as test
    ↓
✅ No more NoSuchMethodError
```

---

## Summary

The issue was that utility classes were hardcoded to use the project's DriverManager, but tests were using HeadlessDriverManager. The factory pattern ensures both use the same DriverManager based on the execution mode.

**Time to Fix**: ~10 minutes  
**Risk Level**: Low (factory pattern is safe)  
**Testing Required**: 2 test runs (normal + headless)

