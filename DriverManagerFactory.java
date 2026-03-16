package Base;

import org.openqa.selenium.WebDriver;
import org.openqa.selenium.support.ui.WebDriverWait;

/**
 * DriverManagerFactory - Factory pattern to get the correct DriverManager.
 * 
 * This factory ensures that all code (tests, utilities, page objects) uses
 * the same DriverManager based on the execution mode:
 * - "headless" mode → HeadlessDriverManager
 * - "project" mode → Project's DriverManager
 * 
 * This solves the problem where utility classes were hardcoded to use
 * the project's DriverManager while tests used HeadlessDriverManager.
 */
public class DriverManagerFactory {
    
    private static final String DRIVER_MANAGER_PROPERTY = "driverManager";
    private static final String HEADLESS_MODE = "headless";
    private static final String PROJECT_MODE = "project";
    
    private DriverManagerFactory() {
        // Utility class, no instantiation
    }
    
    /**
     * Get the appropriate WebDriver based on execution mode.
     * 
     * @return WebDriver instance from either HeadlessDriverManager or DriverManager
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
     * 
     * @return WebDriverWait instance from either HeadlessDriverManager or DriverManager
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
     * Reads from Resource/config.properties file.
     * 
     * @param key The property key to retrieve
     * @return The property value, or null if not found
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
     * Cleans up resources for either HeadlessDriverManager or DriverManager.
     */
    public static void quitDriver() {
        String mode = System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
        
        if (HEADLESS_MODE.equals(mode)) {
            HeadlessDriverManager.quitDriver();
        } else {
            DriverManager.quitDriver();
        }
    }
    
    /**
     * Get the current execution mode.
     * 
     * @return "headless" or "project"
     */
    public static String getExecutionMode() {
        return System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE);
    }
    
    /**
     * Check if running in headless mode.
     * 
     * @return true if driverManager=headless, false otherwise
     */
    public static boolean isHeadlessMode() {
        return HEADLESS_MODE.equals(System.getProperty(DRIVER_MANAGER_PROPERTY, PROJECT_MODE));
    }
}
