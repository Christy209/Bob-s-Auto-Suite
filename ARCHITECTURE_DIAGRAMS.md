# AutoSuite Headless Mode - Architecture Diagram & Flow

## System Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                          AUTOSUITE FLUTTER APP                              │
│                                                                               │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │                      RunOptionsDialog                                │   │
│  │  ┌─────────────────────────────────────────────────────────────┐    │   │
│  │  │ Execution Mode Selection:                                   │    │   │
│  │  │ • Headless (no UI, faster)                                  │    │   │
│  │  │ • Parallel (multiple threads)                               │    │   │
│  │  │ • TestNG (suite execution)                                  │    │   │
│  │  │ • Select Test Cases (manual)                                │    │   │
│  │  │                                                              │    │   │
│  │  │ Browser Selection: Chrome / Edge / Firefox                  │    │   │
│  │  └─────────────────────────────────────────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    │                                         │
│                                    ▼                                         │
│  ┌────────��─────────────────────────────────────────────────────────────┐   │
│  │                    MavenRunner Service                               │   │
│  │  ┌─────────────────────────────────────────────────────────────┐    │   │
│  │  │ 1. Call ExecutionConfigService.setConfig()                 │    │   │
│  │  │ 2. Build Maven command with system properties:             │    │   │
│  │  │    - -DdriverManager=headless|project                      │    │   │
│  │  │    - -DexecutionMode=headless|normal                       │    │   │
│  │  │    - -Dbrowser=chrome|edge|firefox                         │    │   │
│  │  │ 3. Execute: mvn test (in project directory)                │    │   │
│  │  │ 4. Stream output to UI                                     │    │   │
│  │  └────────────────────────────────────��────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    │                                         │
│                                    ▼                                         │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │              ExecutionConfigService                                  │   │
│  │  ┌─────────────────────────────────────────────────────────────┐    │   │
│  │  │ 1. Ensure ExecutionConfigServer.jar is running             │    │   │
│  │  │ 2. Health check: GET /api/health                           │    │   │
│  │  │ 3. Set config: POST /api/config                            │    │   │
│  │  │    {mode: "headless", browser: "edge"}                     │    │   │
│  │  │ 4. Retry logic: 10 attempts, 500ms delay                   │    │   │
│  │  └─────────────────────────────────────────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    │ HTTP POST
                                    │ /api/config
                                    ▼
┌────────────────────────────────────────────────────��────────────────────────┐
│                    JAVA BACKEND (localhost:8080)                             │
│                                                                               │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │              ExecutionConfigServer                                   │   │
│  │  ┌──────────────────────��──────────────────────────────────────┐    │   │
│  │  │ REST API Server:                                            │    │   │
│  │  │ • GET /api/health → {status: "ok"}                         │    │   │
│  │  │ • GET /api/config → {mode: "...", browser: "..."}          │    │   │
│  │  │ • POST /api/config → Store config in ConcurrentHashMap     │    │   │
│  │  │                                                              │    │   │
│  │  │ Config Storage:                                             │    │   │
│  │  │ • mode: "headless" | "normal"                              │    │   │
│  │  │ • browser: "chrome" | "edge" | "firefox"                   │    │   │
│  │  └─────────────────────────────────────────────────────────────┘    │   │
│  └────────────────────────────────────────────��─────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────────┘
                                    │
                                    │ Maven execution
                                    │ (system properties)
                                    ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                    PROJECT DIRECTORY (Maven)                                 │
│                                                                               │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │  Maven + TestNG                                                      │   │
��  │  ┌─────────────────────────────────────────────────────────────┐    │   │
│  │  │ Command:                                                    │    │   │
│  │  │ mvn test \                                                  │    │   │
│  │  │   -DdriverManager=headless \                               │    │   │
│  │  │   -DexecutionMode=headless \                               │    │   │
│  │  │   -Dbrowser=edge                                           │    │   │
│  │  │                                                              │    │   │
│  │  │ 1. Load test classes                                       │    │   │
│  │  │ 2. Initialize test suite                                   │    │   │
│  │  │ 3. Call BaseTest.setUp()                                   │    │   │
│  │  └─────────────────────────────────────────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    │                                         │
│                                    ▼                                         │
│  ┌──────────────────────────────────────────────────────────────────────┐   │
│  │              BaseTest.java (Project)                                 │   │
│  │  ┌─────────────────────────────────────────────────────────────┐    │   │
│  │  │ @BeforeMethod                                              │    │   │
│  │  │ public void setUp() {                                      │    │   │
│  │  │   String mode = System.getProperty("driverManager",        │    │   │
│  │  │                                    "project");             │    │   │
│  │  │                                                              │    │   │
│  │  │   if ("headless".equals(mode)) {                           │    │   │
│  │  │     driver = HeadlessDriverManager.getDriver();            │    │   │
│  │  │   } else {                                                 │    │   │
│  │  │     driver = DriverManager.getDriver();                    │    │   │
│  │  │   }                                                         │    │   │
│  │  │ }                                                           │    │   │
│  │  └─────────────────────────────────────────────────────────────┘    │   │
│  └──────────────────────────────────────────────────────────────────────┘   │
│                                    │                                         │
│                    ┌───────────────┴───────────────┐                         │
│                    ▼                               ▼                         │
│  ┌──────────────────────────────┐   ┌──────────────────────────────┐        │
│  │  HeadlessDriverManager       │   │  Project DriverManager       │        │
│  │  (AutoSuite Backend)         │   │  (Project Original)          │        │
│  │                              │   │                              │        │
│  │ ✅ Used when:                │   │ ✅ Used when:                │        │
│  │ driverManager=headless       │   │ driverManager=project        │        │
│  │                              │   │                              │        │
│  │ • Initializes WebDriver      │   │ • Initializes WebDriver      │        │
│  │   with headless options      │   │   with normal options        │        │
│  │ • --headless=new             │   │ • UI visible                 │        │
│  │ • --window-size=1920,1080    │   │ • Project-specific config    │        │
│  │ • --disable-gpu              │   │ • NEVER MODIFIED             │        │
│  │ • --no-sandbox               │   │                              │        │
│  │ • Supports Chrome, Edge,     │   │ ✅ PROTECTED:                │        │
│  │   Firefox                    │   │ • No changes from AutoSuite  │        │
│  │                              │   │ • Only used in normal mode   │        │
│  │ ✅ ISOLATED:                 │   │ • Completely independent     │        │
│  │ • Separate implementation    │   │                              │        │
│  │ • No project dependencies    │   │                              │        │
│  │ • Can be updated independently   │                              │        │
│  └──────────────────────────────┘   └──────────────────────────────┘        │
│                    │                               │                         │
│                    ▼                               ▼                         │
│  ┌──────────────────────────────┐   ┌──────────────────────────────┐        │
│  │  Test Execution (Headless)   │   │  Test Execution (Normal)     │        │
│  │                              │   │                              │        │
│  │ • No browser window          │   │ • Browser window visible     │        │
│  │ • Faster execution           │   │ • Normal speed               │        │
│  │ • Lower memory usage         │   │ • Higher memory usage        │        │
│  │ • Suitable for CI/CD         │   │ • Suitable for development   │        │
│  └──────────────────────────────┘   └──────────────────────────────┘        │
└─────────────────────────────────────────────────────────────────────────────┘
```

---

## Execution Flow Sequence Diagram

```
User                AutoSuite UI        ExecutionConfig    Maven/TestNG    BaseTest
 │                      │                  Service             │              │
 │  Select Headless     │                    │                 │              │
 ├─────────────────────>│                    │                 │              │
 │                      │  Start Server      │                 │              │
 │                      ├───────────────────>│                 │              │
 │                      │  Health Check      │                 │              │
 │                      ├───────────────────>│                 │              │
 │                      │  Set Config        │                 │              │
 │                      ├───────────────────>│                 │              │
 │                      │  {mode: headless}  │                 │              │
 │                      │                    │                 │              │
 │                      │  Run Maven         │                 │              │
 │                      ├────────────────────────────────────>│              │
 │                      │  -DdriverManager   │                 │              │
 │                      │  =headless         │                 │              │
 │                      │                    │                 │  setUp()     │
 │                      │                    │                 ├─────────────>│
 │                      │                    │                 │  Check prop  │
 │                      │                    │                 │  driverMgr   │
 │                      │                    │                 │<─────────────┤
 │                      │                    │                 │  Use Headless│
 │                      │                    │                 │  DriverMgr   │
 │                      │                    │                 │              │
 │                      │  Stream Logs       │                 │              │
 │                      │<────────────────────────────────────┤              │
 │  Display Logs        │                    │                 │              │
 │<─────────────────────┤                    │                 │              │
 │                      │                    │                 │  Tests Run   │
 │                      │                    │                 │  (Headless)  │
 │                      │                    │                 │              │
 │                      │  Test Complete     │                 │              │
 │                      │<────────────────────────────────────┤              │
 │  Show Results        │                    │                 │              │
 │<─────────────────────┤                    │                 │              │
 │                      │                    │                 │              │
```

---

## Data Flow Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                         CONFIGURATION FLOW                                   │
└─────────────────────────────────────────────────────────────────────────────┘

User Input (RunOptionsDialog)
    │
    ├─ Execution Mode: "Headless"
    ├─ Browser: "Edge"
    └─ Parallel Threads: 1
         │
         ▼
MavenRunner.runMavenTestLive()
    │
    ├─ Call ExecutionConfigService.setConfig()
    │   │
    │   ├─ mode: ExecutionMode.headless
    │   └─ browser: "edge"
    │        │
    │        ▼
    │   ExecutionConfigService.ensureServerRunning()
    │   │
    │   ├─ Start ExecutionConfigServer.jar
    │   ├─ Health check: GET /api/health
    │   └─ Set config: POST /api/config
    │        │
    │        ▼
    │   ExecutionConfigServer (Java)
    │   │
    │   └─ Store in ConcurrentHashMap:
    │      {
    │        "mode": "headless",
    │        "browser": "edge"
    │      }
    │
    └─ Build Maven command:
       │
       ├─ -DdriverManager=headless
       ├─ -DexecutionMode=headless
       ├─ -Dbrowser=edge
       └─ test
            │
            ▼
       Maven Process (in project directory)
       │
       └─ System.getProperty("driverManager") → "headless"
            │
            ▼
       BaseTest.setUp()
       │
       ├─ Detect: driverManager = "headless"
       │
       └─ Use HeadlessDriverManager.getDriver()
            │
            ▼
       HeadlessDriverManager
       │
       ├─ Read System.getProperty("browser") → "edge"
       │
       └─ Initialize EdgeDriver with headless options:
          {
            "--headless=new",
            "--window-size=1920,1080",
            "--disable-gpu",
            "--no-sandbox",
            "--disable-dev-shm-usage"
          }
            │
            ▼
       Test Execution (Headless)
```

---

## Component Interaction Matrix

```
┌──────────────────────┬──────────────────┬──────────────────┬──────────────────┐
│ Component            │ Communicates With│ Protocol         │ Purpose          │
├──────────���───────────┼──────────────────┼──────────────────┼──────────────────┤
│ RunOptionsDialog     │ MavenRunner      │ Dart Function    │ Pass options     │
├──────────────────────┼──────────────────┼──────────────────┼──────────────────┤
│ MavenRunner          │ ExecConfigSvc    │ Dart Function    │ Set config       │
│                      │ Maven Process    │ Process.start()  │ Execute tests    │
├──────────────────────┼──────────────────┼──────────────────┼──────────────────┤
│ ExecConfigService    │ ExecConfigServer │ HTTP REST        │ Manage server    │
├──────────────────────┼──────────────────┼──────────────────��──────────────────┤
│ ExecConfigServer     │ Maven Process    │ System Props     │ Provide config   │
├──────────────────────┼──────────────────┼──────────────────┼──────────────────┤
│ Maven                │ BaseTest         │ Java Reflection  │ Run tests        │
├──────────────────────┼──────────────────┼──────────────────┼──────────────────┤
│ BaseTest             │ HeadlessDriverMgr│ Java Class       │ Get WebDriver    │
│                      │ Project DriverMgr│ Java Class       │ Get WebDriver    │
├──────────────────────┼──────────────────┼──────────────────┼──────────────────┤
│ HeadlessDriverManager│ WebDriver        │ Selenium API     │ Control browser  │
├──────────────────────┼──────────────────┼──────────────────┼──────────────────┤
│ Project DriverManager│ WebDriver        │ Selenium API     │ Control browser  │
└──────────────────────┴──────────────────┴──────────────────┴──────────────────┘
```

---

## Mode Selection Decision Tree

```
                    ┌─────────────────────────────┐
                    │  User Selects Execution     │
                    │  Mode in AutoSuite UI       │
                    └──────────────┬──────────────┘
                                   │
                    ┌─────────────��┴──────────────┐
                    │                             │
                    ▼                             ▼
            ┌──────────────────┐        ┌──────────────────┐
            │  Headless Mode   │        │  Normal Mode     │
            └────────┬─────────┘        └────────┬─────────┘
                     │                           │
                     ▼                           ▼
        ┌────────────────────────┐   ┌────────────────────────┐
        │ Set driverManager=     │   │ Set driverManager=     │
        │ "headless"             │   │ "project"              │
        └────────────┬───────────┘   └────────────┬───────────┘
                     │                           │
                     ▼                           ▼
        ┌─────���──────────────────┐   ┌────────────────────────┐
        │ BaseTest.setUp()       │   │ BaseTest.setUp()       │
        │ detects property       │   │ detects property       │
        └────────────┬───────────┘   └────────────┬───────────┘
                     │                           │
                     ▼                           ▼
        ┌────────────────────────┐   ┌────────────────────────┐
        │ Use HeadlessDriver     │   │ Use Project Driver     │
        │ Manager                │   │ Manager                │
        └────────────┬───────────┘   └────────────┬───────────┘
                     │                           │
                     ▼                           ▼
        ┌────────────────────────┐   ┌���───────────────────────┐
        │ Initialize WebDriver   │   │ Initialize WebDriver   │
        │ with headless options: │   │ with normal options:   │
        │ • --headless=new       │   │ • UI visible           │
        │ • --disable-gpu        │   │ • Project config       │
        │ • --no-sandbox         │   │                        │
        └────────────┬───────────┘   └────────────┬───────────┘
                     │                           │
                     ▼                           ▼
        ┌────────────────────────┐   ┌────────────────────────┐
        │ Tests Execute          │   │ Tests Execute          │
        │ (No UI, Faster)        │   │ (With UI, Normal)      │
        └────────────────────────┘   └────────────────────────┘
```

---

## Protection Mechanism

```
┌────────────────────────────────────────────────────────���────────────────────┐
│                    PROJECT DRIVERMANAGER PROTECTION                          │
└─────────────────────────────────────────────────────────────────────────────┘

Project Directory Structure:
├── src/main/java/Base/
│   ├── DriverManager.java ✅ PROTECTED
│   │   └─ Never modified by AutoSuite
│   │   └─ Only used when driverManager=project
│   │   └─ Completely independent
│   │
│   └── BaseTest.java (Updated with mode detection)
│       └─ Checks System.getProperty("driverManager")
│       └─ Routes to correct DriverManager
│       └─ No modifications to DriverManager itself

Execution Paths:

Normal Mode:
  BaseTest.setUp()
    └─ System.getProperty("driverManager") = "project"
       └─ driver = DriverManager.getDriver()
          └─ Project's original code runs unchanged

Headless Mode:
  BaseTest.setUp()
    └─ System.getProperty("driverManager") = "headless"
       └─ driver = HeadlessDriverManager.getDriver()
          └─ AutoSuite's backend code runs
          └─ Project's DriverManager is never called

Key Protection Points:
✅ No imports of HeadlessDriverManager in project's DriverManager
✅ No conditional logic in project's DriverManager
✅ No modifications to project's DriverManager source code
✅ Project's DriverManager can be updated independently
✅ Headless mode can be updated independently
✅ No cross-dependencies between implementations
```

---

## Summary

This architecture ensures:

1. **Complete Isolation**: Project DriverManager never touched
2. **Clean Separation**: Headless and normal modes use different implementations
3. **Flexible Configuration**: Easy switching via system properties
4. **Backward Compatibility**: Default behavior unchanged
5. **Scalability**: Can add more modes without affecting existing code
6. **Maintainability**: Each component has single responsibility

---

**Document Version**: 1.0  
**Last Updated**: 2026-03-09  
**Status**: Architecture Documented ✅
