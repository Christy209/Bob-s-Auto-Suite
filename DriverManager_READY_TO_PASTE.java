package Base;

import java.util.concurrent.TimeUnit;

import org.openqa.selenium.WebDriver;
import org.openqa.selenium.chrome.ChromeDriver;
import org.openqa.selenium.chrome.ChromeOptions;
import org.openqa.selenium.edge.EdgeDriver;
import org.openqa.selenium.edge.EdgeOptions;
import org.openqa.selenium.firefox.FirefoxDriver;
import org.openqa.selenium.firefox.FirefoxOptions;

/**
 * Ready-to-paste `DriverManager`.
 * - Reads `executionMode` from JVM system property: `-DexecutionMode=headless|normal` (default: normal)
 * - Reads optional `browser` property: `-Dbrowser=chrome|edge|firefox` (default: chrome)
 * - Applies headless arguments for Chromium-based browsers using `--headless=new` (modern) or `--headless` fallback
 * - Prints debug lines to console to verify which mode is used
 *
 * Usage example (mvn):
 *   mvn test -DexecutionMode=headless -Dbrowser=edge
 */
public class DriverManager {
    static WebDriver driver;

    public static void initializeDriver() {
        // Read properties passed via -D
        String executionMode = System.getProperty("executionMode", "normal");
        String browser = System.getProperty("browser", "chrome").toLowerCase();

        boolean isHeadless = "headless".equalsIgnoreCase(executionMode) || "headless".equalsIgnoreCase(System.getenv("EXECUTION_MODE"));

        System.out.println("[DriverManager] executionMode = " + executionMode);
        System.out.println("[DriverManager] browser = " + browser);
        System.out.println("[DriverManager] isHeadless = " + isHeadless);

        try {
            switch (browser) {
                case "edge":
                    initializeEdge(isHeadless);
                    break;
                case "firefox":
                case "mozilla":
                    initializeFirefox(isHeadless);
                    break;
                default:
                    initializeChrome(isHeadless);
                    break;
            }

            driver.manage().timeouts().implicitlyWait(10, TimeUnit.SECONDS);
            System.out.println("[DriverManager] WebDriver initialized successfully");
        } catch (Exception e) {
            System.err.println("[DriverManager] Failed to initialize WebDriver: " + e.getMessage());
            e.printStackTrace();
            throw e;
        }
    }

    private static void initializeChrome(boolean isHeadless) {
        ChromeOptions options = new ChromeOptions();
        if (isHeadless) {
            // Modern headless
            try {
                options.addArguments("--headless=new");
            } catch (Exception ex) {
                options.addArguments("--headless");
            }
            options.addArguments("--disable-gpu");
            options.addArguments("--no-sandbox");
            options.addArguments("--disable-dev-shm-usage");
            options.addArguments("--window-size=1920,1080");
            System.out.println("[DriverManager] Configured Chrome for HEADLESS mode");
        } else {
            System.out.println("[DriverManager] Configured Chrome for NORMAL mode (visible browser)");
        }
        driver = new ChromeDriver(options);
    }

    private static void initializeEdge(boolean isHeadless) {
        EdgeOptions options = new EdgeOptions();
        if (isHeadless) {
            try {
                options.addArguments("--headless=new");
            } catch (Exception ex) {
                options.addArguments("--headless");
            }
            options.addArguments("--disable-gpu");
            options.addArguments("--no-sandbox");
            options.addArguments("--disable-dev-shm-usage");
            options.addArguments("--window-size=1920,1080");
            System.out.println("[DriverManager] Configured Edge for HEADLESS mode");
        } else {
            System.out.println("[DriverManager] Configured Edge for NORMAL mode (visible browser)");
        }
        driver = new EdgeDriver(options);
    }

    private static void initializeFirefox(boolean isHeadless) {
        FirefoxOptions options = new FirefoxOptions();
        if (isHeadless) {
            options.addArguments("--headless");
            System.out.println("[DriverManager] Configured Firefox for HEADLESS mode");
        } else {
            System.out.println("[DriverManager] Configured Firefox for NORMAL mode (visible browser)");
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
            try {
                driver.quit();
                System.out.println("[DriverManager] WebDriver quit");
            } catch (Exception e) {
                System.err.println("[DriverManager] Error quitting driver: " + e.getMessage());
            }
            driver = null;
        }
    }
}
