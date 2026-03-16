package Base;

import java.util.concurrent.TimeUnit;
import java.net.URL;
import java.net.HttpURLConnection;
import org.openqa.selenium.WebDriver;
import org.openqa.selenium.chrome.ChromeDriver;
import org.openqa.selenium.chrome.ChromeOptions;

/**
 * DriverManager - Initializes WebDriver with execution mode from REST API
 * 
 * Reads execution mode from http://localhost:8080/api/executionMode
 * 
 * Modes:
 *   - "headless": Chrome runs without GUI (no browser window)
 *   - "normal": Chrome runs with visible browser window
 */
public class DriverManager {
    static WebDriver driver;
    private static final String CONFIG_API_URL = "http://localhost:8080/api/executionMode";
    private static final int TIMEOUT_SECONDS = 5;

    public static void initializeDriver() {
        String executionMode = fetchExecutionModeFromAPI();
        boolean isHeadless = "headless".equalsIgnoreCase(executionMode);
        
        System.out.println("╔═══════════════════════════════════════════════════════════╗");
        System.out.println("║  Execution Mode: " + (isHeadless ? "HEADLESS" : "NORMAL  ") + "                            ║");
        System.out.println("╚═══════════════════════════════════════════════════════════╝");
        
        ChromeOptions options = new ChromeOptions();
        
        if (isHeadless) {
            System.out.println("✅ Configuring Chrome for HEADLESS mode (no browser GUI)");
            
            // Modern Chrome headless (96+)
            options.addArguments("--headless=new");
            
            // Recommended stability options
            options.addArguments("--disable-gpu");
            options.addArguments("--no-sandbox");
            options.addArguments("--disable-dev-shm-usage");
            options.addArguments("--disable-software-rasterizer");
            
            // Set window size for consistent rendering
            options.addArguments("--window-size=1920,1080");
            options.addArguments("--start-maximized");
            
            // Optional: Disable images/CSS for faster execution
            // options.addArguments("--blink-settings=imagesEnabled=false");
            
        } else {
            System.out.println("✅ Configuring Chrome for NORMAL mode (browser visible)");
        }
        
        try {
            driver = new ChromeDriver(options);
            driver.manage().timeouts().implicitlyWait(10, TimeUnit.SECONDS);
            System.out.println("✅ WebDriver initialized successfully\n");
        } catch (Exception e) {
            System.err.println("❌ Failed to initialize WebDriver: " + e.getMessage());
            e.printStackTrace();
            throw e;
        }
    }

    /**
     * Fetches execution mode from REST API
     * Fallback to "normal" if API is unreachable
     */
    private static String fetchExecutionModeFromAPI() {
        try {
            URL url = new URL(CONFIG_API_URL);
            HttpURLConnection connection = (HttpURLConnection) url.openConnection();
            connection.setRequestMethod("GET");
            connection.setConnectTimeout(TIMEOUT_SECONDS * 1000);
            connection.setReadTimeout(TIMEOUT_SECONDS * 1000);
            
            int responseCode = connection.getResponseCode();
            
            if (responseCode == HttpURLConnection.HTTP_OK) {
                String response = readResponse(connection);
                String mode = parseMode(response);
                System.out.println("[DriverManager] Mode from API: " + mode);
                return mode;
            } else {
                System.out.println("[DriverManager] API returned status: " + responseCode);
                return "normal"; // Fallback
            }
        } catch (Exception e) {
            System.out.println("[DriverManager] ⚠️  Could not reach API at " + CONFIG_API_URL);
            System.out.println("[DriverManager] Error: " + e.getMessage());
            System.out.println("[DriverManager] Defaulting to NORMAL mode");
            return "normal"; // Fallback
        }
    }

    private static String readResponse(HttpURLConnection connection) throws Exception {
        java.io.BufferedReader reader = new java.io.BufferedReader(
            new java.io.InputStreamReader(connection.getInputStream())
        );
        StringBuilder response = new StringBuilder();
        String line;
        while ((line = reader.readLine()) != null) {
            response.append(line);
        }
        reader.close();
        return response.toString();
    }

    private static String parseMode(String jsonResponse) {
        // Simple JSON parsing: extract "mode":"headless" or "mode":"normal"
        if (jsonResponse.contains("\"mode\":\"headless\"")) {
            return "headless";
        } else if (jsonResponse.contains("\"mode\":\"normal\"")) {
            return "normal";
        }
        return "normal"; // Default fallback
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
                System.out.println("✅ WebDriver quit successfully");
            } catch (Exception e) {
                System.err.println("⚠️  Error quitting driver: " + e.getMessage());
            }
            driver = null;
        }
    }
}
