package Base;

import io.github.bonigarcia.wdm.WebDriverManager;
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

import java.io.FileInputStream;
import java.io.IOException;
import java.time.Duration;
import java.util.List;
import java.util.Properties;
import java.util.Set;

/**
 * Backend/IDE-managed DriverManager used for AutoSuite runs.
 *
 * This class is designed to be API-compatible with project DriverManager
 * implementations so that existing project code compiled against
 * Base.DriverManager (e.g. Utilities.Login1, TestCases) can run
 * without modification when this implementation is present on the
 * classpath.
 *
 * Key goals:
 * - Provide static methods: getDriver(), getWait(), getProperty(String),
 *   login(), selectionsolution(), stabilize(), ensureMenuVisible(),
 *   reinitializeDriver(), quitDriver().
 * - Support headless mode for multiple browsers (edge/chrome/firefox)
 *   based on the system property "browser".
 * - Read configuration from Resource/config.properties relative to
 *   the project working directory.
 *
 * WARNING:
 * This class is intended to be used as a drop-in backend replacement
 * at runtime. The project may still have its own Base.DriverManager
 * source file; whichever version appears first on the classpath will
 * be used by the JVM.
 */
public class DriverManager {

    private static WebDriver driver;
    protected static WebDriverWait wait;
    static String projectPath = System.getProperty("user.dir");

    private DriverManager() {}

    /* =====================================================
                     DRIVER INITIALIZATION
       ===================================================== */

    /**
     * Get a singleton WebDriver instance. The concrete browser is
     * selected via system property "browser" (edge/chrome/firefox),
     * defaulting to edge. All browsers are started in headless mode.
     */
    public static WebDriver getDriver() {
        if (driver == null) {
            String browser = System.getProperty("browser", "edge");

            System.out.println("=======================================");
            System.out.println("AUTO SUITE IDE BACKEND DRIVER ACTIVE");
            System.out.println("Browser: " + browser);
            System.out.println("Mode: HEADLESS (backend)");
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

            try {
                driver.manage().window().maximize();
            } catch (Exception ignore) {}

            driver.manage().timeouts().implicitlyWait(Duration.ofSeconds(2));
            wait = new WebDriverWait(driver, Duration.ofSeconds(15));

            System.out.println("✅ Backend WebDriver initialized successfully");
        }
        return driver;
    }

    public static WebDriverWait getWait() {
        if (wait == null) {
            getDriver();
        }
        return wait;
    }

    private static WebDriver initializeChromeHeadless() {
        WebDriverManager.chromedriver().setup();
        ChromeOptions options = new ChromeOptions();

        System.out.println("🔧 Starting Chrome in HEADLESS mode (backend)");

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

    private static WebDriver initializeEdgeHeadless() {
        WebDriverManager.edgedriver().setup();
        EdgeOptions options = new EdgeOptions();

        System.out.println("🔧 Starting Edge in HEADLESS mode (backend)");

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

    private static WebDriver initializeFirefoxHeadless() {
        WebDriverManager.firefoxdriver().setup();
        FirefoxOptions options = new FirefoxOptions();

        System.out.println("🔧 Starting Firefox in HEADLESS mode (backend)");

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

        int attempts = 0;
        boolean switched = false;
        while (attempts < 3 && !switched) {
            try {
                getWait().until(ExpectedConditions.frameToBeAvailableAndSwitchToIt("loginFrame"));
                switched = true;
            } catch (WebDriverException wde) {
                System.out.println("[login] WebDriverException while switching to loginFrame: " + wde.getMessage());
                if (wde.getMessage() != null && wde.getMessage().toLowerCase().contains("communicat")) {
                    System.out.println("[login] Detected communication failure with browser; attempting to reinitialize driver (attempt " + (attempts + 1) + ")");
                    try {
                        reinitializeDriver();
                    } catch (Exception re) {
                        System.out.println("[login] reinitializeDriver failed: " + re.getMessage());
                    }
                    driver = getDriver();
                    wait = new WebDriverWait(driver, Duration.ofSeconds(15));
                }
                try {
                    Thread.sleep(1000);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                }
                attempts++;
            } catch (Exception ex) {
                System.out.println("[login] Exception while waiting for loginFrame: " + ex.getMessage());
                try {
                    Thread.sleep(500);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                }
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

        selectionsolution();

        System.out.println("Logged in as: " + userID);
    }

    public static void selectionsolution() {
        try {
            stabilize();

            getDriver().switchTo().frame(0);

            WebElement dropdownElement =
                    getWait().until(ExpectedConditions.visibilityOfElementLocated(By.id("appSelect")));

            Select dropdown = new Select(dropdownElement);
            dropdown.selectByValue("CoreServer");

            try {
                WebDriverWait alertWait = new WebDriverWait(getDriver(), Duration.ofSeconds(5));
                Alert alert = alertWait.until(ExpectedConditions.alertIsPresent());
                System.out.println("Alert text: " + alert.getText());
                alert.accept();
                System.out.println("✅ Solution alert accepted");
            } catch (TimeoutException e) {
                System.out.println("No alert appeared");
            }

            getDriver().switchTo().defaultContent();
            stabilize();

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

    /**
     * Project-style config loader: reads from Resource/config.properties
     * relative to the working directory (user.dir).
     */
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
                        MENU VISIBILITY HELPER
       ===================================================== */

    public static void ensureMenuVisible() {
        try {
            int attempts = 0;
            while (attempts < 6) {
                try {
                    getDriver().switchTo().defaultContent();
                    WebDriverWait fw = new WebDriverWait(getDriver(), Duration.ofSeconds(10));
                    fw.until(ExpectedConditions.frameToBeAvailableAndSwitchToIt("loginFrame"));
                    fw.until(ExpectedConditions.visibilityOfElementLocated(By.id("menuSelect")));
                    getDriver().switchTo().defaultContent();
                    System.out.println("✅ ensureMenuVisible: menuSelect visible");
                    return;
                } catch (Exception e) {
                    try {
                        WebDriverWait aw = new WebDriverWait(getDriver(), Duration.ofSeconds(2));
                        Alert a = aw.until(ExpectedConditions.alertIsPresent());
                        System.out.println("[ensureMenuVisible] Alert present: " + a.getText());
                        a.accept();
                        System.out.println("[ensureMenuVisible] Alert accepted");
                    } catch (Exception ignore) {}
                    try {
                        Thread.sleep(1000);
                    } catch (InterruptedException ie) {
                        Thread.currentThread().interrupt();
                    }
                    attempts++;
                }
            }

            System.out.println("⚠️ ensureMenuVisible: menuSelect still not found after retries");

            try {
                getDriver().switchTo().defaultContent();
                List<WebElement> frames = getDriver().findElements(By.tagName("iframe"));
                for (int i = 0; i < frames.size(); i++) {
                    try {
                        getDriver().switchTo().defaultContent();
                        getDriver().switchTo().frame(i);
                        if (!getDriver().findElements(By.id("menuSelect")).isEmpty()) {
                            System.out.println("✅ ensureMenuVisible: found menuSelect in iframe index " + i);
                            getDriver().switchTo().defaultContent();
                            return;
                        }
                    } catch (Exception fe) {
                        // ignore and continue
                    }
                }

                List<WebElement> frames2 = getDriver().findElements(By.tagName("frame"));
                for (int i = 0; i < frames2.size(); i++) {
                    try {
                        getDriver().switchTo().defaultContent();
                        getDriver().switchTo().frame(i);
                        if (!getDriver().findElements(By.id("menuSelect")).isEmpty()) {
                            System.out.println("✅ ensureMenuVisible: found menuSelect in frame index " + i);
                            getDriver().switchTo().defaultContent();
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
            try {
                getDriver().switchTo().defaultContent();
            } catch (Exception ignore) {}
        }
    }

    /* =====================================================
                         REINITIALIZE DRIVER
       ===================================================== */

    public static WebDriver reinitializeDriver() {
        try {
            if (driver != null) {
                try {
                    driver.quit();
                } catch (Exception ignore) {}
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
                               QUIT
       ===================================================== */

    public static void quitDriver() {
        if (driver != null) {
            try {
                driver.quit();
                System.out.println("Backend DriverManager: Driver quit successfully");
            } catch (Exception e) {
                System.err.println("Error quitting driver: " + e.getMessage());
            } finally {
                driver = null;
                wait = null;
            }
        }
    }
}
