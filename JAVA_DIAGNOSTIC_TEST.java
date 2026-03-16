package Base;

import org.testng.annotations.Test;

/**
 * Quick diagnostic test to verify executionMode property is passed from Dart
 * Run: mvn test -DexecutionMode=headless -Dtest=HeadlessModeVerification
 */
public class HeadlessModeVerification {
    
    @Test
    public void verifyHeadlessModeProperty() {
        System.out.println("\n========================================");
        System.out.println("EXECUTION MODE VERIFICATION TEST");
        System.out.println("========================================");
        
        // Read the property that Dart passes
        String executionMode = System.getProperty("executionMode");
        String browser = System.getProperty("browser");
        
        System.out.println("executionMode (Dart → JVM): " + executionMode);
        System.out.println("browser: " + browser);
        System.out.println("========================================\n");
        
        if ("headless".equalsIgnoreCase(executionMode)) {
            System.out.println("✅ HEADLESS MODE DETECTED");
            System.out.println("   Browser should NOT popup during tests");
            System.out.println("   DriverManager should add: --headless=new");
        } else if ("normal".equalsIgnoreCase(executionMode)) {
            System.out.println("✅ NORMAL MODE DETECTED");
            System.out.println("   Browser WILL popup during tests");
        } else {
            System.out.println("⚠️  MODE UNDEFINED: " + executionMode);
            System.out.println("   Default: normal (browser visible)");
        }
        
        // Verify DriverManager reads it the same way
        DriverManager.initializeDriver();
        
        // Verify it actually created the driver
        if (DriverManager.getDriver() != null) {
            System.out.println("✅ WebDriver initialized successfully");
            System.out.println("   Title: " + DriverManager.getDriver().getTitle());
        } else {
            System.out.println("❌ WebDriver is null - initialization failed!");
        }
        
        DriverManager.quitDriver();
        System.out.println("✅ Test completed\n");
    }
}
