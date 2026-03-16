package Base;

import org.openqa.selenium.*;
import org.openqa.selenium.chrome.ChromeDriver;
import org.openqa.selenium.chrome.ChromeOptions;
import org.openqa.selenium.edge.EdgeDriver;
import org.openqa.selenium.edge.EdgeOptions;
import org.openqa.selenium.firefox.FirefoxDriver;
import org.openqa.selenium.firefox.FirefoxOptions;
import org.openqa.selenium.support.ui.ExpectedConditions;
import org.openqa.selenium.support.ui.Select;
import org.openqa.selenium.support.ui.WebDriverWait;
import io.github.bonigarcia.wdm.WebDriverManager;

import java.io.FileInputStream;
import java.io.IOException;
import java.time.Duration;
import java.util.Properties;
import java.util.Set;

/**
 * HeadlessDriverManager - Backend DriverManager for headless test execution.
 * 
 * This class handles headless mode for Chrome, Edge, and Firefox browsers.
 * It follows the same pattern as the project's DriverManager but with headless options.
 * 
 * The browser type is passed via system property "browser" (chrome, edge, firefox).
 * Default is edge.
 * 
 * This is a standalone DriverManager - it does NOT modify the original DriverManager.
 */
public class HeadlessDriverManager {

    private static WebDriver driver;
    protected static WebDriverWait wait;
    static String projectPath = System.getProperty("user.dir");

    private HeadlessDriverManager() {}

    /* =====================================================
                     DRIVER INITIALIZATION
       ===================================================== */

    public static WebDriver getDriver() {
        if (driver == null) {
            // Get browser from system property, default to edge
            String browser = System.getProperty("browser", "edge");
            
            System.out.println("=======================================");
            System.out.println("AUTO SUITE IDE HEADLESS DRIVER ACTIVE");
            System.out.println("Browser: " + browser);
            System.out.println("Mode: HEADLESS");
            System.out.println("=======================================");

            switch (browser.toLowerCase()) {
                case "chrome":
                    driver = initializeChromeHeadless();
                    break;
                case "firefox":
                    driver = initializeFirefoxHeadless();
                    break;
                case "edge":
                default:
                    driver = initializeEdgeHeadless();
                    break;
            }

            driver.manage().window().maximize();
            driver.manage().timeouts().implicitlyWait(Duration.ofSeconds(2));
            wait = new WebDriverWait(driver, Duration.ofSeconds(15));
            
            System.out.println("✅ Headless WebDriver initialized successfully");
        }
        return driver;
    }

    public static WebDriverWait getWait() {
        if (wait == null) {
            getDriver();
        }
        return wait;
    }

    /* =====================================================
                        CHROME (HEADLESS)
       ===================================================== */

    private static WebDriver initializeChromeHeadless() {
        WebDriverManager.chromedriver().setup();
        ChromeOptions options = new ChromeOptions();
        
        System.out.println("🔧 Starting Chrome in HEADLESS mode");
        
        options.addArguments("--headless=new");
        options.addArguments("--window-size=1920,1080");
        options.addArguments("--disable-gpu");
        options.addArguments("--no-sandbox");
        options.addArguments("--disable-dev-shm-usage");
        options.addArguments("--disable-blink-features=AutomationControlled");
        options.addArguments("--disable-extensions");
        options.addArguments("--disable-popup-blocking");
        options.setAcceptInsecureCerts(true);
        
        return new ChromeDriver(options);
    }

    /* =====================================================
                        EDGE (HEADLESS)
       ===================================================== */

    private static WebDriver initializeEdgeHeadless() {
        WebDriverManager.edgedriver().setup();
        EdgeOptions options = new EdgeOptions();
        
        System.out.println("🔧 Starting Edge in HEADLESS mode");
        
        options.addArguments("--headless=new");
        options.addArguments("--window-size=1920,1080");
        options.addArguments("--disable-gpu");
        options.addArguments("--no-sandbox");
        options.addArguments("--disable-dev-shm-usage");
        options.addArguments("--disable-blink-features=AutomationControlled");
        options.addArguments("--disable-extensions");
        options.addArguments("--disable-popup-blocking");
        options.setAcceptInsecureCerts(true);
        
        return new EdgeDriver(options);
    }

    /* =====================================================
                        FIREFOX (HEADLESS)
       ===================================================== */

    private static WebDriver initializeFirefoxHeadless() {
        WebDriverManager.firefoxdriver().setup();
        FirefoxOptions options = new FirefoxOptions();
        
        System.out.println("🔧 Starting Firefox in HEADLESS mode");
        
        options.addArguments("--headless");
        options.addArguments("--width=1920");
        options.addArguments("--height=1080");
        options.setAcceptInsecureCerts(true);
        
        return new FirefoxDriver(options);
    }

    /* =====================================================
                         LOGIN
       ===================================================== */

    public static void login(String userID, String password) {
        WebDriver driver = getDriver();
        driver.get(getProperty("url"));

        stabilize();

        try {
            getWait().until(ExpectedConditions.elementToBeClickable(By.id("details-button"))).click();
            getWait().until(ExpectedConditions.elementToBeClickable(By.id("proceed-link"))).click();
        } catch (Exception e) {
            System.out.println("SSL warning not present, continuing...");
        }

        // make frame wait resilient: retry a few times and attempt to reinitialize driver if communication failure occurs
        int attempts = 0;
        boolean switched = false;
        while (attempts < 3 && !switched) {
            try {
                getWait().until(ExpectedConditions.frameToBeAvailableAndSwitchToIt("loginFrame"));
                switched = true;
            } catch (WebDriverException wde) {
                System.out.println("[login] WebDriverException while switching to loginFrame: " + wde.getMessage());
                // If communication error (browser died), attempt a reinitialize and retry
                if (wde.getMessage() != null && wde.getMessage().toLowerCase().contains("communicat")) {
                    System.out.println("[login] Detected communication failure with browser; attempting to reinitialize driver (attempt " + (attempts+1) + ")");
                    try {
                        reinitializeDriver();
                    } catch (Exception re) {
                        System.out.println("[login] reinitializeDriver failed: " + re.getMessage());
                    }
                    // refresh local references
                    driver = getDriver();
                    wait = new WebDriverWait(driver, Duration.ofSeconds(15));
                }
                // brief backoff
                try { Thread.sleep(1000); } catch (InterruptedException ie) { Thread.currentThread().interrupt(); }
                attempts++;
            } catch (Exception ex) {
                System.out.println("[login] Exception while waiting for loginFrame: " + ex.getMessage());
                try { Thread.sleep(500); } catch (InterruptedException ie) { Thread.currentThread().interrupt(); }
                attempts++;
            }
        }

        if (!switched) {
            throw new RuntimeException("Unable to switch to loginFrame after retries");
        }

        driver.findElement(By.id("usertxt")).clear();
        driver.findElement(By.id("usertxt")).sendKeys(userID);
        driver.findElement(By.id("passtxt")).clear();
        driver.findElement(By.id("passtxt")).sendKeys(password);
        driver.findElement(By.id("Submit")).click();

        driver.switchTo().defaultContent();
        stabilize();

        // Solution selection
        selectionsolution();

        System.out.println("Logged in as: " + userID);
    }

    /* =====================================================
                     SOLUTION SELECT
       ===================================================== */

    public static void selectionsolution() {
        try {
            stabilize();

            driver.switchTo().frame(0);

            WebElement dropdownElement =
                    getWait().until(ExpectedConditions.visibilityOfElementLocated(By.id("appSelect")));

            Select dropdown = new Select(dropdownElement);
            dropdown.selectByValue("CoreServer");

            // Handle the alert properly
            try {
                WebDriverWait alertWait = new WebDriverWait(driver, Duration.ofSeconds(5));
                Alert alert = alertWait.until(ExpectedConditions.alertIsPresent());
                System.out.println("Alert text: " + alert.getText());
                alert.accept();
                System.out.println("✅ Solution alert accepted");
            } catch (TimeoutException e) {
                System.out.println("No alert appeared");
            }

            driver.switchTo().defaultContent();  // exit frame
            stabilize();           // wait for app reload

         } catch (Exception e) {
             System.out.println("Solution selection issue: " + e.getMessage());
         }
    }

    /* =====================================================
                     STABILITY ENGINE
       ===================================================== */

    public static void stabilize() {
        ensureSingleWindow();
        waitForPageLoad();
    }

    private static void waitForPageLoad() {
        new WebDriverWait(getDriver(), Duration.ofSeconds(20))
                .until(d -> ((JavascriptExecutor) d)
                        .executeScript("return document.readyState").equals("complete"));
    }

    private static void ensureSingleWindow() {
        Set<String> windows = getDriver().getWindowHandles();
        if (windows.size() > 1) {
            String current = getDriver().getWindowHandle();
            for (String w : windows) {
                if (!w.equals(current)) {
                    getDriver().switchTo().window(w);
                    break;
                }
            }
        }
    }

    /* =====================================================
                         CONFIG
       ===================================================== */

    public static String getProperty(String key) {
        try {
            FileInputStream configFile =
                    new FileInputStream(projectPath + "/Resource/config.properties");
            Properties propertyObj = new Properties();
            propertyObj.load(configFile);
            return propertyObj.getProperty(key);
        } catch (IOException e) {
            e.printStackTrace();
            return null;
        }
    }

    /* =====================================================
                     MENU VISIBILITY
       ===================================================== */

    public static void ensureMenuVisible() {
        try {
            int attempts = 0;
            while (attempts < 6) {
                try {
                    driver.switchTo().defaultContent();
                    WebDriverWait fw = new WebDriverWait(driver, Duration.ofSeconds(10));
                    fw.until(ExpectedConditions.frameToBeAvailableAndSwitchToIt("loginFrame"));
                    fw.until(ExpectedConditions.visibilityOfElementLocated(By.id("menuSelect")));
                    driver.switchTo().defaultContent();
                    System.out.println("✅ ensureMenuVisible: menuSelect visible");
                    return;
                } catch (Exception e) {
                    // Try to accept any blocking alert then retry
                    try {
                        WebDriverWait aw = new WebDriverWait(driver, Duration.ofSeconds(2));
                        Alert a = aw.until(ExpectedConditions.alertIsPresent());
                        System.out.println("[ensureMenuVisible] Alert present: " + a.getText());
                        a.accept();
                        System.out.println("[ensureMenuVisible] Alert accepted");
                    } catch (Exception ignore) {}
                    // small backoff before retry
                    try { Thread.sleep(1000); } catch (InterruptedException ie) { Thread.currentThread().interrupt(); }
                    attempts++;
                }
            }

            System.out.println("⚠️ ensureMenuVisible: menuSelect still not found after retries");

            // Fallback: search through all frames recursively to find menuSelect
            try {
                driver.switchTo().defaultContent();
                java.util.List<org.openqa.selenium.WebElement> frames = driver.findElements(By.tagName("iframe"));
                for (int i = 0; i < frames.size(); i++) {
                    try {
                        driver.switchTo().defaultContent();
                        driver.switchTo().frame(i);
                        if (!driver.findElements(By.id("menuSelect")).isEmpty()) {
                            System.out.println("✅ ensureMenuVisible: found menuSelect in iframe index " + i);
                            driver.switchTo().defaultContent();
                            return;
                        }
                    } catch (Exception fe) {
                        // ignore and continue
                    }
                }
                // Also check <frame> tags (older pages)
                java.util.List<org.openqa.selenium.WebElement> frames2 = driver.findElements(By.tagName("frame"));
                for (int i = 0; i < frames2.size(); i++) {
                    try {
                        driver.switchTo().defaultContent();
                        driver.switchTo().frame(i);
                        if (!driver.findElements(By.id("menuSelect")).isEmpty()) {
                            System.out.println("✅ ensureMenuVisible: found menuSelect in frame index " + i);
                            driver.switchTo().defaultContent();
                            return;
                        }
                    } catch (Exception fe) {
                        // ignore
                    }
                }
            } catch (Exception e) {
                System.out.println("⚠️ ensureMenuVisible fallback frame scan failed: " + e.getMessage());
            }

         } catch (Exception ex) {
             System.out.println("⚠️ ensureMenuVisible failed: " + ex.getMessage());
         } finally {
             try { driver.switchTo().defaultContent(); } catch (Exception ignore) {}
         }
    }

    /* =====================================================
                    DRIVER REINITIALIZE
       ===================================================== */

    /**
     * Reinitialize the WebDriver instance by quitting the existing one (if any)
     * and creating a fresh driver. Useful if the browser process died or
     * communication with the remote end failed.
     */
    public static WebDriver reinitializeDriver() {
        try {
            if (driver != null) {
                try { driver.quit(); } catch (Exception ignore) {}
            }
        } catch (Exception ignore) {
            System.out.println("⚠ Old driver session already dead.");
        }
        driver = null;
  
        driver = getDriver();
        wait = new WebDriverWait(driver, Duration.ofSeconds(15));
        return driver;
    }

    /* =====================================================
                    DRIVER QUIT
       ===================================================== */

    /**
     * Quits the WebDriver instance.
     */
    public static void quitDriver() {
        if (driver != null) {
            try {
                driver.quit();
                System.out.println("HeadlessDriverManager: Driver quit successfully");
            } catch (Exception e) {
                System.err.println("Error quitting driver: " + e.getMessage());
            } finally {
                driver = null;
                wait = null;
            }
        }
    }
}
