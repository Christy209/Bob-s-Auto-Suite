# Java Headless Mode - Debugging & Implementation

## Step 1: Verify the Property is Being Passed

Check your Maven console output when you run headless mode. You should see:

```
[INFO] Scanning for projects...
[INFO] 
[INFO] Building ODCM 0.0.1-SNAPSHOT
[INFO] 
[INFO] --- maven-surefire-plugin:2.22.2:test (default-test) @ ODCM ---
[INFO] Running TestCases.TC01_IssuingdocumentaryCreditMaintenance
```

**Look for the Dart app's EXEC line in console:**
```
EXEC: mvn test -DexecutionMode=headless
```

If you see this, the Dart app is correctly sending the property. ✅

## Step 2: Verify the Property is Reaching Java

Add this debug code to your `DriverManager.java` immediately in the `initializeDriver()` method:

```java
public static void initializeDriver() {
    // ✅ DEBUG: Print what we receive
    String executionMode = System.getProperty("executionMode", "UNDEFINED");
    System.out.println("===== DEBUG: executionMode = " + executionMode + " =====");
    
    boolean isHeadless = "headless".equalsIgnoreCase(executionMode);
    System.out.println("===== DEBUG: isHeadless = " + isHeadless + " =====");
    
    ChromeOptions options = new ChromeOptions();
    
    if (isHeadless) {
        System.out.println("===== DEBUG: ADDING HEADLESS ARGUMENTS =====");
        options.addArguments("--headless=new");  // or just "--headless"
        options.addArguments("--disable-gpu");
        options.addArguments("--no-sandbox");
        options.addArguments("--disable-dev-shm-usage");
        options.addArguments("--window-size=1920,1080");
    } else {
        System.out.println("===== DEBUG: RUNNING IN NORMAL MODE (BROWSER VISIBLE) =====");
    }
    
    driver = new ChromeDriver(options);
    System.out.println("===== DEBUG: ChromeDriver initialized =====");
    driver.manage().timeouts().implicitlyWait(10, TimeUnit.SECONDS);
}
```

**Expected console output when headless:**
```
===== DEBUG: executionMode = headless =====
===== DEBUG: isHeadless = true =====
===== DEBUG: ADDING HEADLESS ARGUMENTS =====
===== DEBUG: ChromeDriver initialized =====
```

**If you see `UNDEFINED` instead of `headless`**, the property isn't reaching Java — verify Step 1.

## Step 3: Complete Production Implementation

Replace your `DriverManager.java` with this bulletproof version:

```java
package Base;

import java.util.concurrent.TimeUnit;
import org.openqa.selenium.WebDriver;
import org.openqa.selenium.chrome.ChromeDriver;
import org.openqa.selenium.chrome.ChromeOptions;
import org.openqa.selenium.firefox.FirefoxDriver;
import org.openqa.selenium.firefox.FirefoxOptions;

public class DriverManager {
    static WebDriver driver;

    public static void initializeDriver() {
        String executionMode = System.getProperty("executionMode", "normal");
        boolean isHeadless = "headless".equalsIgnoreCase(executionMode);
        
        // Detect browser from system property or default to Chrome
        String browser = System.getProperty("browser", "chrome").toLowerCase();
        
        if ("firefox".equals(browser)) {
            initializeFirefoxDriver(isHeadless);
        } else {
            initializeChromeDriver(isHeadless);
        }
        
        driver.manage().timeouts().implicitlyWait(10, TimeUnit.SECONDS);
    }

    private static void initializeChromeDriver(boolean isHeadless) {
        ChromeOptions options = new ChromeOptions();
        
        if (isHeadless) {
            // ✅ CRITICAL: Modern Chrome headless syntax (ChromeDriver 96+)
            options.addArguments("--headless=new");
            
            // Recommended for headless stability
            options.addArguments("--disable-gpu");
            options.addArguments("--no-sandbox");
            options.addArguments("--disable-dev-shm-usage");
            options.addArguments("--disable-software-rasterizer");
            
            // Set window size (required for some sites)
            options.addArguments("--window-size=1920,1080");
            
            System.out.println("🔹 Chrome initialized in HEADLESS mode");
        } else {
            System.out.println("🔹 Chrome initialized in NORMAL mode (browser visible)");
        }
        
        driver = new ChromeDriver(options);
    }

    private static void initializeFirefoxDriver(boolean isHeadless) {
        FirefoxOptions options = new FirefoxOptions();
        
        if (isHeadless) {
            options.addArguments("--headless");
            System.out.println("🔹 Firefox initialized in HEADLESS mode");
        } else {
            System.out.println("🔹 Firefox initialized in NORMAL mode (browser visible)");
        }
        
        driver = new FirefoxDriver(options);
    }

    public static WebDriver getDriver() {
        if (driver == null) {
            initializeDriver();
        }
        return driver;
    }

    public static void quitDriver() {
        if (driver != null) {
            driver.quit();
            driver = null;
            System.out.println("🔹 WebDriver quit");
        }
    }
}
```

## Step 4: Verify WebDriver Logs

Chrome headless should show in ChromeDriver logs. After making changes, run:

```bash
mvn test -DexecutionMode=headless
```

Look for in your test output/logs:
- ✅ See: `🔹 Chrome initialized in HEADLESS mode`
- ✅ Should NOT see: Chrome window popping up
- ❌ If you see: `🔹 Chrome initialized in NORMAL mode` → Java isn't reading headless property

## Troubleshooting Decision Tree

### Q: IS Chrome window still popping up?

**Option A: Dart isn't sending the property**
- Check: Look for `EXEC: mvn test -DexecutionMode=headless` in **Dart console**
- Fix: Restart the Dart app and try again

**Option B: Property not reaching Java**
- Check: Add debug println → does it print `executionMode = UNDEFINED`?
- Fix: Make sure test is actually calling `DriverManager.initializeDriver()`
- Verify: Base class or @BeforeMethod/@BeforeClass calls it

**Option C: Headless flag not applied to driver**
- Check: Do you see `ADDING HEADLESS ARGUMENTS` in logs?
- Fix: Ensure `options.addArguments("--headless=new")` is called
- Verify: ChromeDriver version supports headless (use `--headless=new` not just `--headless`)

**Option D: Chrome ignores headless flag**
- Check: Add `--verbose` to Maven output: `mvn -X test -DexecutionMode=headless`
- Fix: Update Chrome and ChromeDriver to same version
- Try: Use `--headless=new` (newer syntax) instead of `--headless`

## Common Mistakes to Avoid

❌ **Wrong:** `options.addArguments("headless");` (missing `--`)  
✅ **Correct:** `options.addArguments("--headless=new");`

❌ **Wrong:** Not calling `initializeDriver()` in test setup  
✅ **Correct:** Call it in `@BeforeMethod` or test class constructor

❌ **Wrong:** Multiple DriverManager classes with different implementations  
✅ **Correct:** Single `DriverManager.java` in `src/main/java/Base/`

❌ **Wrong:** System.getProperty() after driver is created  
✅ **Correct:** Read property BEFORE creating ChromeDriver options

## Verification Checklist

After implementing the code above, verify:

- [ ] `EXEC: mvn test -DexecutionMode=headless` appears in Dart console
- [ ] Test output shows `🔹 Chrome initialized in HEADLESS mode`
- [ ] Chrome window does NOT appear during test
- [ ] Test still passes and finds elements correctly
- [ ] Normal mode still shows browser (run: `mvn test -DexecutionMode=normal`)

## Quick Test (Manual Command)

```bash
cd D:\backup_code\Eclipseworkspace\outwardDocumentary

# Headless test (browser should NOT appear)
mvn test -DexecutionMode=headless

# Normal test (browser SHOULD appear)
mvn test -DexecutionMode=normal
```

If headless still shows the browser, the Java code isn't implementing headless correctly. Paste the console output here and I'll help debug.
