import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Creates a Maven project structure for a new project and returns its path.
///
/// This function creates the folder inside the user's standard
/// documents directory in a cross-platform way and generates a standard
/// Maven layout (src/main/java, pom.xml, etc.).
Future<String> createProjectStructure(
  String projectName, {
  String? projectRootPath,
  List<String>? extraDirs,
  Map<String, String>? extraFiles,
  String packageName = 'com.test.login',
  bool createDefaultPackage = false,
  bool createSourceFolders = false,
}) async {
  if (projectName.isEmpty || projectName.contains(RegExp(r'[\\/]'))) {
    throw ArgumentError(
      "Project name cannot be empty or contain path separators.",
    );
  }

  String projectPath;
  if (projectRootPath != null && projectRootPath.isNotEmpty) {
    projectPath = p.normalize(projectRootPath);
  } else {
    final Directory documentsDir = await getApplicationDocumentsDirectory();
    final String basePath = p.join(documentsDir.path, 'desktopapp');
    projectPath = p.join(basePath, projectName);

    // Safety: ensure projectPath is within basePath
    if (!p.isWithin(basePath, projectPath) &&
        p.normalize(basePath) != p.normalize(projectPath)) {
      throw FileSystemException(
        'Attempted to create a project outside the workspace.',
        projectPath,
      );
    }
  }

  // CRITICAL: Create the project directory itself first (recursive ensures parent dirs also created)
  await Directory(projectPath).create(recursive: true);

  final List<String> dirsToCreate = [];

  // Optionally create the standard source/resource folders and reports folder.
  if (createSourceFolders) {
    // Create both Java source folders and resource folders for a complete Maven structure.
    // This includes src/main/java, src/main/resources, src/test/java, src/test/resources
    dirsToCreate.addAll([
      p.join(projectPath, 'src', 'main', 'java'),
      p.join(projectPath, 'src', 'main', 'resources'),
      p.join(projectPath, 'src', 'test', 'java'),
      p.join(projectPath, 'src', 'test', 'resources'),
    ]);
  } else {
    // still create the project root so the folder exists
    dirsToCreate.add(projectPath);
  }

  for (final dir in dirsToCreate) {
    await Directory(dir).create(recursive: true);
  }

  // Create any additional directories requested by the caller (relative to project root)
  if (extraDirs != null) {
    for (final rel in extraDirs) {
      final String abs = p.join(projectPath, rel);
      await Directory(abs).create(recursive: true);
    }
  }

  if (createDefaultPackage) {
    // Create a professional-grade sample project structure.
    // This includes a thread-safe DriverManager and a BaseTest class.

    // 1. Create the Base package for core framework classes.
    final String basePackagePath = p.joinAll([
      projectPath,
      'src',
      'main',
      'java',
      'Base',
    ]);
    await Directory(basePackagePath).create(recursive: true);

    // 2. Create the provided DriverManager.java.
    await _createFileIfNotExists(
      p.join(basePackagePath, 'DriverManager.java'),
      _generateDriverManagerJava(),
    );

    // 3. Create a BaseTest.java to handle driver setup/teardown.
    await _createFileIfNotExists(
      p.join(basePackagePath, 'BaseTest.java'),
      _generateBaseTestJava(),
    );

    // 4. Create the user-defined package for sample tests.
    final List<String> packageParts = packageName.split('.');
    final String sampleTestPackagePath = p.joinAll([
      projectPath,
      'src',
      'test',
      'java',
      ...packageParts,
    ]);
    await Directory(sampleTestPackagePath).create(recursive: true);

    // 5. Create a sample test class that uses the new base structure.
    await _createFileIfNotExists(
      p.join(sampleTestPackagePath, 'LoginTest.java'),
      _generateSampleLoginTestJava(packageName),
    );

    // 6. Create a sample config.properties file.
    await createFileInProject(
      projectPath,
      p.join('Resource', 'config.properties'),
      contents: _generateConfigProperties(),
    );
  }

  final File pomFile = File(p.join(projectPath, 'pom.xml'));
  if (!await pomFile.exists()) {
    await pomFile.writeAsString(_generatePomXml(projectName, packageName));
  }

  final File testngFile = File(p.join(projectPath, 'testng.xml'));
  if (!await testngFile.exists()) {
    await testngFile.writeAsString(_generateTestngXml(packageName));
  }

  // Create any additional files requested by the caller. Keys are relative
  // paths from the project root and values are file contents.
  if (extraFiles != null) {
    for (final entry in extraFiles.entries) {
      final String relPath = entry.key;
      final String contents = entry.value;
      final File f = File(p.join(projectPath, relPath));
      await f.parent.create(recursive: true);
      await f.writeAsString(contents);
    }
  }

  // Always create Eclipse project metadata so the generated project can be
  // opened in Eclipse without extra configuration.
  await _createEclipseMetadata(projectPath, projectName);

  // Create .settings directory first before writing files to it
  final Directory settingsDir = Directory(p.join(projectPath, '.settings'));
  await settingsDir.create(recursive: true);

  final File prefs = File(
    p.join(settingsDir.path, 'org.eclipse.jdt.core.prefs'),
  );
  if (!await prefs.exists()) {
    await prefs.writeAsString(_generateEclipseJdtPrefs());
  }

  // Add basic m2e preferences so Eclipse recognizes this as a Maven project
  final File m2ePrefs = File(
    p.join(settingsDir.path, 'org.eclipse.m2e.core.prefs'),
  );
  if (!await m2ePrefs.exists()) {
    await m2ePrefs.writeAsString(_generateEclipseM2ePrefs());
  }

  return projectPath;
}

/// Helper to create standard Eclipse IDE metadata files.
Future<void> _createEclipseMetadata(
  String projectPath,
  String projectName,
) async {
  await _createFileIfNotExists(
    p.join(projectPath, '.project'),
    _generateEclipseProjectXml(projectName),
  );
  await _createFileIfNotExists(
    p.join(projectPath, '.classpath'),
    _generateEclipseClasspathXml(),
  );
}

/// Helper to create a file with content if it doesn't already exist.
Future<void> _createFileIfNotExists(String path, String content) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  if (!await file.exists()) await file.writeAsString(content);
}

String _generatePomXml(String projectName, String groupId) {
  return '''<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>

    <groupId>$groupId</groupId>
    <artifactId>$projectName</artifactId>
    <version>1.0-SNAPSHOT</version>
    <packaging>jar</packaging>

    <properties>
        <project.build.sourceEncoding>UTF-8</project.build.sourceEncoding>
        <maven.compiler.source>17</maven.compiler.source>
        <maven.compiler.target>17</maven.compiler.target>

        <!-- Dependency Versions -->
        <selenium.version>4.22.0</selenium.version>
        <testng.version>7.10.2</testng.version>
        <webdrivermanager.version>5.9.0</webdrivermanager.version>
        <allure.version>2.27.0</allure.version>
        <log4j.version>2.23.1</log4j.version>
        <poi.version>5.2.5</poi.version>
        <slf4j.version>2.0.13</slf4j.version>
        <rest-assured.version>5.4.0</rest-assured.version>
        <json.version>20240303</json.version>

        <!-- AutoSuite Dynamic Properties -->
        <!-- Example: mvn test -Dparallel=tests -DthreadCount=4 -->
        <parallel>false</parallel>
        <threadCount>1</threadCount>
    </properties>

    <dependencies>
        <!-- Selenium WebDriver -->
        <dependency>
            <groupId>org.seleniumhq.selenium</groupId>
            <artifactId>selenium-java</artifactId>
            <version>\${selenium.version}</version>
        </dependency>

        <!-- TestNG -->
        <dependency>
            <groupId>org.testng</groupId>
            <artifactId>testng</artifactId>
            <version>\${testng.version}</version>
            <scope>test</scope>
        </dependency>

        <!-- WebDriverManager for automatic driver management -->
        <dependency>
            <groupId>io.github.bonigarcia</groupId>
            <artifactId>webdrivermanager</artifactId>
            <version>\${webdrivermanager.version}</version>
            <scope>test</scope>
        </dependency>

        <!-- Allure Reporting -->
        <dependency>
            <groupId>io.qameta.allure</groupId>
            <artifactId>allure-testng</artifactId>
            <version>\${allure.version}</version>
        </dependency>

        <!-- Logging with Log4j -->
        <dependency>
            <groupId>org.apache.logging.log4j</groupId>
            <artifactId>log4j-core</artifactId>
            <version>\${log4j.version}</version>
        </dependency>
        <dependency>
            <groupId>org.apache.logging.log4j</groupId>
            <artifactId>log4j-api</artifactId>
            <version>\${log4j.version}</version>
        </dependency>

        <!-- SLF4J Bridge for other logging frameworks -->
        <dependency>
            <groupId>org.slf4j</groupId>
            <artifactId>slf4j-simple</artifactId>
            <version>\${slf4j.version}</version>
            <scope>test</scope>
        </dependency>

        <!-- Apache POI for Excel file handling -->
        <dependency>
            <groupId>org.apache.poi</groupId>
            <artifactId>poi</artifactId>
            <version>\${poi.version}</version>
        </dependency>
        <dependency>
            <groupId>org.apache.poi</groupId>
            <artifactId>poi-ooxml</artifactId>
            <version>\${poi.version}</version>
        </dependency>

        <!-- REST Assured for API testing -->
        <dependency>
            <groupId>io.rest-assured</groupId>
            <artifactId>rest-assured</artifactId>
            <version>\${rest-assured.version}</version>
            <scope>test</scope>
        </dependency>

        <!-- JSON library -->
        <dependency>
            <groupId>org.json</groupId>
            <artifactId>json</artifactId>
            <version>\${json.version}</version>
        </dependency>
    </dependencies>

    <build>
        <testResources>
            <testResource>
                <directory>\${project.basedir}</directory>
                <includes>
                    <include>testng.xml</include>
                </includes>
                <filtering>true</filtering>
            </testResource>
        </testResources>
        <plugins>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-compiler-plugin</artifactId>
                <version>3.13.0</version>
                <configuration>
                    <release>17</release>
                </configuration>
            </plugin>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-surefire-plugin</artifactId>
                <version>3.2.5</version>
                <configuration>
                    <systemPropertyVariables>
                        <executionMode>\${executionMode}</executionMode>
                        <driverManager>\${driverManager}</driverManager>
                        <browser>\${browser}</browser>
                    </systemPropertyVariables>
                    <suiteXmlFiles>
                        <suiteXmlFile>testng.xml</suiteXmlFile>
                    </suiteXmlFiles>
                </configuration>
            </plugin>
            <!-- Shade Plugin for creating a runnable JAR -->
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-shade-plugin</artifactId>
                <version>3.5.3</version>
                <executions>
                    <execution>
                        <phase>package</phase>
                        <goals>
                            <goal>shade</goal>
                        </goals>
                        <configuration>
                            <createDependencyReducedPom>false</createDependencyReducedPom>
                            <transformers>
                                <transformer implementation="org.apache.maven.plugins.shade.resource.ManifestResourceTransformer">
                                    <!-- You might need to change this main class -->
                                    <mainClass>$groupId.App</mainClass>
                                </transformer>
                            </transformers>
                        </configuration>
                    </execution>
                </executions>
            </plugin>
        </plugins>
    </build>

</project>''';
}

String _generateTestngXml(String packageName) {
  return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE suite SYSTEM "https://testng.org/testng-1.0.dtd">
<suite name="DefaultSuite" verbose="1" parallel="\${parallel}" thread-count="\${threadCount}">
	<test name="DefaultTest">
		<classes>
			<class name="$packageName.LoginTest"/>
		</classes>
	</test>
</suite>
''';
}

String _generateDriverManagerJava() {
  return '''package Base;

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

public class DriverManager {

    private static final ThreadLocal<WebDriver> driverThreadLocal = new ThreadLocal<>();
    private static final ThreadLocal<WebDriverWait> waitThreadLocal = new ThreadLocal<>();

    static String projectPath = System.getProperty("user.dir");

    private DriverManager() {}

    /* =====================================================
                     DRIVER INITIALIZATION
       ===================================================== */

    public static WebDriver getDriver() {

        if (driverThreadLocal.get() == null) {

            String executionMode = System.getProperty("executionMode", "normal");

            String browserProperty = System.getProperty("browser");
            String browser = (browserProperty == null || browserProperty.trim().isEmpty())
                    ? "chrome"
                    : browserProperty.trim().toLowerCase();

            boolean isHeadless = executionMode.equalsIgnoreCase("headless");

            System.out.println("🔥 Browser received from Maven: " + browser);
            System.out.println("🔥 Execution Mode: " + executionMode);

            WebDriver driver;

            switch (browser) {

                case "chrome":
                    driver = initializeChrome(isHeadless);
                    break;

                case "edge":
                    driver = initializeEdge(isHeadless);
                    break;

                case "firefox":
                    driver = initializeFirefox(isHeadless);
                    break;

                default:
                    System.out.println("⚠️ Unknown browser. Launching Chrome.");
                    driver = initializeChrome(isHeadless);
                    break;
            }

            driver.manage().timeouts().implicitlyWait(Duration.ofSeconds(10));

            if (!isHeadless) {
                driver.manage().window().maximize();
            }

            driverThreadLocal.set(driver);
            waitThreadLocal.set(new WebDriverWait(driver, Duration.ofSeconds(20)));

            System.out.println("✅ WebDriver initialized for thread: " + Thread.currentThread().getId());
        }

        return driverThreadLocal.get();
    }

    /* =====================================================
                        CHROME
       ===================================================== */

    private static WebDriver initializeChrome(boolean isHeadless) {

        WebDriverManager.chromedriver().setup();
        ChromeOptions options = new ChromeOptions();

        if (isHeadless) {

            System.out.println("🔧 Starting Chrome HEADLESS");

            options.addArguments("--headless=new");
            options.addArguments("--window-size=1920,1080");
            options.addArguments("--disable-gpu");
            options.addArguments("--no-sandbox");
            options.addArguments("--disable-dev-shm-usage");

        } else {

            System.out.println("🔧 Starting Chrome NORMAL");

        }

        options.addArguments("--disable-blink-features=AutomationControlled");

        return new ChromeDriver(options);
    }

    /* =====================================================
                        EDGE
       ===================================================== */

    private static WebDriver initializeEdge(boolean isHeadless) {

        WebDriverManager.edgedriver().setup();
        EdgeOptions options = new EdgeOptions();

        if (isHeadless) {

            System.out.println("🔧 Starting Edge HEADLESS");

            options.addArguments("--headless=new");
            options.addArguments("--window-size=1920,1080");
            options.addArguments("--disable-gpu");
            options.addArguments("--no-sandbox");
            options.addArguments("--disable-dev-shm-usage");

        } else {

            System.out.println("🔧 Starting Edge NORMAL");

        }

        options.addArguments("--disable-blink-features=AutomationControlled");

        return new EdgeDriver(options);
    }

    /* =====================================================
                        FIREFOX
       ===================================================== */

    private static WebDriver initializeFirefox(boolean isHeadless) {

        WebDriverManager.firefoxdriver().setup();
        FirefoxOptions options = new FirefoxOptions();

        if (isHeadless) {

            System.out.println("🔧 Starting Firefox HEADLESS");

            options.addArguments("--headless");

        } else {

            System.out.println("🔧 Starting Firefox NORMAL");

        }

        return new FirefoxDriver(options);
    }

    public static WebDriverWait getWait() {

        if (waitThreadLocal.get() == null) {
            getDriver();
        }

        return waitThreadLocal.get();
    }

    /* =====================================================
                         LOGIN
       ===================================================== */

    public static void login(String userID, String password) {

        WebDriver driver = getDriver();
        WebDriverWait wait = getWait();

        driver.get(getProperty("url"));

        stabilize();

        try {

            wait.until(ExpectedConditions.elementToBeClickable(By.id("details-button"))).click();
            wait.until(ExpectedConditions.elementToBeClickable(By.id("proceed-link"))).click();

        } catch (Exception e) {

            System.out.println("SSL page not shown");
        }

        wait.until(ExpectedConditions.frameToBeAvailableAndSwitchToIt("loginFrame"));

        driver.findElement(By.id("usertxt")).sendKeys(userID);
        driver.findElement(By.id("passtxt")).sendKeys(password);
        driver.findElement(By.id("Submit")).click();

        driver.switchTo().defaultContent();

        stabilize();

        selectionsolution();
    }

    /* =====================================================
                     SOLUTION SELECT
       ===================================================== */

    public static void selectionsolution() {

        try {

            WebDriver driver = getDriver();
            WebDriverWait wait = getWait();

            stabilize();

            driver.switchTo().frame(0);

            WebElement dropdownElement =
                    wait.until(ExpectedConditions.visibilityOfElementLocated(By.id("appSelect")));

            Select dropdown = new Select(dropdownElement);

            dropdown.selectByValue("CoreServer");

            try {

                WebDriverWait alertWait = new WebDriverWait(driver, Duration.ofSeconds(5));

                Alert alert = alertWait.until(ExpectedConditions.alertIsPresent());

                alert.accept();

            } catch (TimeoutException e) {

                System.out.println("No alert shown");
            }

            driver.switchTo().defaultContent();

            stabilize();

        } catch (Exception e) {

            System.out.println("Solution selection error: " + e.getMessage());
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

        new WebDriverWait(getDriver(), Duration.ofSeconds(30))
                .until(d ->
                        ((JavascriptExecutor) d)
                                .executeScript("return document.readyState")
                                .equals("complete"));
    }

    private static void ensureSingleWindow() {

        WebDriver driver = getDriver();

        Set<String> windows = driver.getWindowHandles();

        if (windows.size() > 1) {

            String current = driver.getWindowHandle();

            for (String w : windows) {

                if (!w.equals(current)) {

                    driver.switchTo().window(w);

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
                    DRIVER CLEANUP
       ===================================================== */

    public static void quitDriver() {

        WebDriver driver = driverThreadLocal.get();

        if (driver != null) {

            try {

                driver.quit();

                System.out.println("Driver closed for thread: " + Thread.currentThread().getId());

            } catch (Exception e) {

                System.err.println("Error quitting driver: " + e.getMessage());

            } finally {

                driverThreadLocal.remove();
                waitThreadLocal.remove();
            }
        }
    }
}''';
}

String _generateBaseTestJava() {
  return '''package Base;

import org.testng.annotations.AfterClass;
import org.testng.annotations.BeforeClass;

public class BaseTest {

    @BeforeClass(alwaysRun = true)
    public void setUp() {
        // The getDriver() method in DriverManager handles all initialization.
        DriverManager.getDriver();
    }

    @AfterClass(alwaysRun = true)
    public void tearDown() {
        DriverManager.quitDriver();
    }
}
''';
}

String _generateSampleLoginTestJava(String packageName) {
  return '''package $packageName;

import Base.BaseTest;
import Base.DriverManager;
import org.testng.annotations.Test;

public class LoginTest extends BaseTest {

    @Test
    public void sampleLoginTest() {
        System.out.println("Running a sample login test...");
        // This test uses the login method from the DriverManager.
        // It reads the url, username, and password from /Resource/config.properties
        DriverManager.login(
            DriverManager.getProperty("username"),
            DriverManager.getProperty("password")
        );
        System.out.println("Sample login test completed successfully.");
        // TODO: Add assertions to verify login was successful.
    }
}
''';
}

String _generateConfigProperties() {
  return '''# Sample configuration file
# The sample test will navigate to this URL
url=https://www.google.com

# Credentials for the sample login test
username=testuser
password=testpassword
''';
}

String _generateEclipseProjectXml(String projectName) {
  return '''<?xml version="1.0" encoding="UTF-8"?>
<projectDescription>
  <name>$projectName</name>
  <comment></comment>
  <projects/>
  <buildSpec>
    <buildCommand>
      <name>org.eclipse.jdt.core.javabuilder</name>
      <arguments/>
    </buildCommand>
    <buildCommand>
      <name>org.eclipse.m2e.core.maven2Builder</name>
      <arguments/>
    </buildCommand>
  </buildSpec>
  <natures>
    <nature>org.eclipse.jdt.core.javanature</nature>
    <nature>org.eclipse.m2e.core.maven2Nature</nature>
  </natures>
</projectDescription>
''';
}

String _generateEclipseClasspathXml() {
  return '''<?xml version="1.0" encoding="UTF-8"?>
<classpath>
    <classpathentry kind="src" path="src/main/java"/>
    <classpathentry kind="src" path="src/test/java"/>
    <classpathentry kind="con" path="org.eclipse.jdt.launching.JRE_CONTAINER"/>
    <classpathentry kind="con" path="org.eclipse.m2e.MAVEN2_CLASSPATH_CONTAINER"/>
    <classpathentry kind="output" path="target/classes"/>
</classpath>
''';
}

String _generateEclipseM2ePrefs() {
  return '''eclipse.preferences.version=1
org.eclipse.m2e.core.maven2ProjectConfigurationVersion=1
''';
}

String _generateEclipseJdtPrefs() {
  return '''eclipse.preferences.version=1
org.eclipse.jdt.core.compiler.compliance=17
org.eclipse.jdt.core.compiler.codegen.targetPlatform=17
org.eclipse.jdt.core.compiler.source=17
''';
}

/// Scans a project for test case classes within the 'src/main/java/TestCases' directory.
///
/// Returns a list of fully qualified class names (e.g., "TestCases.LoginTest").
Future<List<String>> scanForTestCases(String projectPath) async {
  final List<String> testClasses = [];

  // Define search paths relative to project root
  // We verify both the standard Maven test location and the custom TestCases location.
  final Map<String, String> searchPaths = {
    p.join('src', 'test', 'java'): p.join('src', 'test', 'java'),
    p.join('src', 'main', 'java', 'TestCases'): p.join('src', 'main', 'java'),
  };

  for (final entry in searchPaths.entries) {
    final dirPath = p.join(projectPath, entry.key);
    final sourceRoot = p.join(projectPath, entry.value);
    final dir = Directory(dirPath);

    if (await dir.exists()) {
      final Stream<FileSystemEntity> files = dir.list(recursive: true);
      await for (final file in files) {
        if (file is File && file.path.endsWith('.java')) {
          // Calculate fully qualified class name based on source root
          final relativePath = p.relative(file.path, from: sourceRoot);
          final className = p
              .withoutExtension(relativePath)
              .replaceAll(Platform.pathSeparator, '.');
          testClasses.add(className);
        }
      }
    }
  }

  testClasses.sort();
  // Use toSet() to remove duplicates if any files are found via multiple paths
  return testClasses.toSet().toList();
}

/// Creates an empty folder inside an existing project.
///
/// [projectPath] should be the absolute path returned by `createProjectStructure`.
/// [relativeDir] is a path relative to the project root (e.g. `src/main/resources/config`).
/// Throws [FileSystemException] if the resolved path is outside the allowed workspace.
Future<String> createFolderInProject(
  String projectPath,
  String relativeDir,
) async {
  final String absProjectPath = p.normalize(projectPath);
  final String absNewDir = p.normalize(p.join(absProjectPath, relativeDir));

  if (!p.isWithin(absProjectPath, absNewDir)) {
    throw FileSystemException(
      'Attempted to create a folder outside the project directory.',
      absNewDir,
    );
  }
  final dir = Directory(absNewDir);
  await dir.create(recursive: true);
  return dir.path;
}

/// Creates or overwrites a file inside an existing project.
///
/// [relativeFilePath] is relative to the project root (e.g. `src/main/resources/app.properties`).
/// Set [overwrite] to true to replace existing files.
Future<File> createFileInProject(
  String projectPath,
  String relativeFilePath, {
  String contents = '',
  bool overwrite = false,
}) async {
  final String absProjectPath = p.normalize(projectPath);
  final String absFilePath = p.normalize(
    p.join(absProjectPath, relativeFilePath),
  );

  if (!p.isWithin(absProjectPath, absFilePath)) {
    throw FileSystemException(
      'Attempted to create a file outside the project directory.',
      absFilePath,
    );
  }
  final File f = File(absFilePath);
  await f.parent.create(recursive: true);
  if (overwrite || !await f.exists()) {
    await f.writeAsString(contents);
  }
  return f;
}

/// Creates a Java package inside an existing project.
///
/// [location] can be 'main', 'test', or 'both' to specify where to create the package.
/// Ensures the appropriate source folders exist and can optionally create a simple main class file.
Future<String> createPackageInProject(
  String projectPath,
  String packageName, {
  String location = 'both', // 'main', 'test', or 'both'
  String mainClassName = 'App',
  bool createMainClass = false,
}) async {
  final String absProjectPath = p.normalize(projectPath);
  final List<String> packageParts = packageName.split('.');

  String? mainPackagePath;
  String? testPackagePath;

  if (location == 'main' || location == 'both') {
    mainPackagePath = p.joinAll([
      absProjectPath,
      'src',
      'main',
      'java',
      ...packageParts,
    ]);
    if (!p.isWithin(absProjectPath, mainPackagePath)) {
      throw FileSystemException(
        'Attempted to create a package outside the project directory.',
        mainPackagePath,
      );
    }
    await Directory(mainPackagePath).create(recursive: true);
  }

  if (location == 'test' || location == 'both') {
    testPackagePath = p.joinAll([
      absProjectPath,
      'src',
      'test',
      'java',
      ...packageParts,
    ]);
    if (!p.isWithin(absProjectPath, testPackagePath)) {
      throw FileSystemException(
        'Attempted to create a package outside the project directory.',
        testPackagePath,
      );
    }
    await Directory(testPackagePath).create(recursive: true);
  }

  if (createMainClass && mainPackagePath != null) {
    final File mainClass = File(p.join(mainPackagePath, '$mainClassName.java'));
    if (!await mainClass.exists()) {
      final String classContents =
          '''package $packageName;

public class $mainClassName {
    public static void main(String[] args) {
        System.out.println("Hello from $mainClassName");
    }
}
''';
      await mainClass.writeAsString(classContents);
    }
  }

  return mainPackagePath ?? testPackagePath ?? '';
}

/// Checks if the directory at [projectPath] contains a pom.xml file.
Future<bool> isMavenProject(String projectPath) async {
  final String absProjectPath = p.normalize(projectPath);
  final File pom = File(p.join(absProjectPath, 'pom.xml'));
  return await pom.exists();
}

/// Deletes a project directory recursively after simple safety checks.
///
/// This refuses to delete arbitrary folders unless a `pom.xml` exists in
/// the provided `projectPath` (simple heuristic for Maven projects).
Future<void> deleteProject(String projectPath) async {
  final String absProjectPath = p.normalize(projectPath);
  final Directory dir = Directory(absProjectPath);
  if (!await dir.exists()) {
    throw FileSystemException('Project path does not exist', absProjectPath);
  }

  final File pom = File(p.join(absProjectPath, 'pom.xml'));
  if (!await pom.exists()) {
    throw FileSystemException(
      'Refusing to delete: not a recognized Maven project (missing pom.xml)',
      absProjectPath,
    );
  }

  await dir.delete(recursive: true);
}

/// Copies a list of external files into a target directory inside the project.
///
/// Useful for importing multiple resources (like Excel files) into the project at once.
Future<void> importFilesToDirectory(
  String targetDirectoryPath,
  List<String> sourceFilePaths,
) async {
  final targetDir = Directory(targetDirectoryPath);
  if (!await targetDir.exists()) {
    await targetDir.create(recursive: true);
  }

  final int existingFileCount = await getFileCountInDirectory(targetDirectoryPath);

  if (existingFileCount + sourceFilePaths.length > 20) {
    throw Exception('Import failed: The target folder cannot contain more than 20 files.');
  }

  for (final path in sourceFilePaths) {
    final file = File(path);
    if (await file.exists()) {
      final filename = p.basename(path);
      final destPath = p.join(targetDirectoryPath, filename);
      await file.copy(destPath);
    }
  }
}

/// Moves a file or directory [sourcePath] into [targetDirectoryPath].
Future<void> moveFileOrDirectory(String sourcePath, String targetDirectoryPath) async {
  final String fileName = p.basename(sourcePath);
  final String destPath = p.join(targetDirectoryPath, fileName);

  // Basic Validation
  if (sourcePath == destPath) return; // Dropped in same location
  if (p.isWithin(sourcePath, destPath)) {
    throw FileSystemException('Cannot move a directory into itself.', sourcePath);
  }

  final type = FileSystemEntity.typeSync(sourcePath);
  if (type == FileSystemEntityType.file) {
    await File(sourcePath).rename(destPath);
  } else if (type == FileSystemEntityType.directory) {
    await Directory(sourcePath).rename(destPath);
  }
}

/// Counts the number of files (non-recursively) in a given directory.
///
/// Returns 0 if the directory does not exist.
Future<int> getFileCountInDirectory(String directoryPath) async {
  final dir = Directory(directoryPath);
  if (!await dir.exists()) {
    return 0;
  }
  int count = 0;
  await for (final entity in dir.list()) {
    if (entity is File) {
      count++;
    }
  }
  return count;
}
