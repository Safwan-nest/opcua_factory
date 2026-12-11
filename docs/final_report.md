# Final Project Report — OPC UA Automated Manufacturing Line

- **GitHub Repo:** https://github.com/Safwan-nest/opcua_factory
- **Branches:** `main` and `dev`
- **Tools Used:** C (`open62541`, `CMake`, `CTest`), Node-RED, GitHub Actions (`gcovr`, `cppcheck`, `flawfinder`, `gitleaks`), Bash scripts

---

## Quick Summary

| Guideline Section | Status | Where to Find It |
| :--- | :--- | :--- |
| **1. Functional Delivery** | Done | C OPC UA server (`main.c`, `engine.c`, `logic.c`, `variables.c`, `hierarchy.c`, `config.c`, `ua_helpers.c`) and Node-RED dashboard (`node-red/flows.json`) |
| **2. Engineering Knowledge & Code Quality** | Done | [uml_diagrams.md](uml_diagrams.md), [c4_diagrams.md](c4_diagrams.md), [design_pattern.md](design_pattern.md), all C files under 200 lines |
| **3. Git & Repo Management** | Done | `main` and `dev` branches, all changes merged through Pull Requests with CI checks |
| **4. Testing & Security KPIs** | Passing | 30 / 30 tests passed, 94% line coverage, 0 `cppcheck` errors, 0 high/critical `flawfinder` issues, 0 leaked secrets |
| **5. Build, CI/CD & Deployment** | Done | `.github/workflows/ci.yml`, `scripts/deploy.sh`, `scripts/rollback.sh` |
| **6. Weekly Reports & Demo** | Done | Consolidated in this Week 4 Final Report |

---

## 1. What Was Built (Guidelines 1.1 – 1.3)

All planned features for the OPC UA server and the Node-RED dashboard are complete and working:

- **Settings (`config.c`, `config.ini`):** Loads server host, port (`4840`), default target (`100`), speeds, cycle times, and housing capacities from `config.ini`. Falls back to safe defaults if the file is missing or has invalid numbers.
- **Factory Structure (`hierarchy.c`, `variables.c`):** Creates `Factory01` → `ProductionLine01` → `FeedingStation`, `AssemblyStation`, and `InspectionStation` with live OPC UA variables (line state, target, produced/accepted/rejected counts, production rate, alarms, warnings, and station settings).
- **Control & Simulation (`logic.c`, `engine.c`, `ua_helpers.c`):**
  - Supports 4 OPC UA methods: `StartLine`, `StopLine`, `ResetFault`, and `ResetCounters`.
  - Runs every `500 ms` to move items from Feeding → Assembly → Inspection.
  - Rejects every 10th product, stops automatically when the target is reached, shows warnings when one station is too fast or too slow, and triggers an overload fault if a station's housing fills up.
  - Checks `FaultInjection` (`1..3`) every `1000 ms` and blocks starting until the fault is cleared (`0`) and `ResetFault` is called.
  - Writes important events (start, stop, completed, rejected, fault) to `events.log`.
- **Node-RED Dashboard (`node-red/flows.json`):** A 70-node dashboard with 5 UI groups (`Line Overview & Alarms`, `Production Controls`, `Feeding Station`, `Assembly Station`, `Inspection Station`) to start/stop the line, change targets/speeds, inject/reset faults, and watch live values.

---

## 2. Engineering Knowledge & Code Quality (Guidelines 2.1 – 2.9)

### 2.1 UML Diagrams
- Saved in [docs/uml_diagrams.md](uml_diagrams.md):
  - **Use-Case Diagram:** Shows what the `Factory Operator` and `Plant Engineer` can do in the system.
  - **Sequence Diagram:** Shows step-by-step how Node-RED, the OPC UA server (`logic.c`), the engine (`engine.c`), and `events.log` talk when starting, running, faulting, and resetting.

### 2.2 C4 Diagrams (Level 1 & Level 2)
- Saved in [docs/c4_diagrams.md](c4_diagrams.md):
  - **C4 Level 1 (System Context):** Shows the whole system as one box, the user, `config.ini`, and `events.log`.
  - **C4 Level 2 (Container):** Shows the main running parts inside the system (Node-RED Dashboard, C OPC UA Server on port `4840`, `config.ini`, and `events.log`).

### 2.3 SOLID Principles (Simple Explanation + Examples)
1. **Single Responsibility:** Each C file has one job (`config.c` reads settings, `hierarchy.c` builds folders, `variables.c` adds variables, `ua_helpers.c` reads/writes OPC UA values, `logic.c` binds methods/timers, `engine.c` runs the factory logic, `main.c` starts the server).
2. **Open/Closed:** We can change speeds, capacities, and targets in `config.ini` or from Node-RED without changing `engine.c`.
3. **Liskov Substitution:** In `main.c`, our custom `g_filtered_logger` follows the `open62541` `UA_Logger` format and works anywhere the default logger works.
4. **Interface Segregation:** Each module has a small `.h` file (`engine.h`, `config.h`, `ua_helpers.h`, etc.), so tests like `test_week2.c` only include what they need.
5. **Dependency Inversion:** `engine.c` uses simple helper functions (`ua_helpers.h`) and data structs (`EngineState`, `AppConfig`) instead of mixing raw `open62541` setup code into the factory logic.

### 2.4 Design Patterns
- Saved in [docs/design_pattern.md](design_pattern.md):
  - **Finite State Machine (FSM):** `engine.c` uses `EngineState` to control transitions between `STOPPED`, `RUNNING`, and `FAULT` (plus `IDLE` when feeding finishes early). Unsafe actions (like starting during a fault) are blocked.
  - **Callback / Observer Pattern:** `logic.c` registers method callbacks (`StartLine`, `StopLine`, `ResetFault`, `ResetCounters`) and timer callbacks (`500 ms` and `1000 ms`) with `open62541`, keeping network code separate from `engine.c`.

### 2.5 Practical Linux Operations
1. **Processes:** Checking, stopping, and starting `factory_server` in the background (`pgrep`, `pkill`, `nohup`, `SIGINT`/`SIGTERM`).
2. **Permissions:** Making the server binary and deploy scripts executable (`chmod +x`).
3. **Networking:** Running OPC UA over TCP port `4840` (`opc.tcp://127.0.0.1:4840`) and checking port readiness (`nc -zv` / `/dev/tcp`).
4. **Logs:** Saving production events in `events.log` and server output in `server.log`.
5. **Environment Variables:** Using `LD_LIBRARY_PATH`, `HOME`, `CMAKE_PREFIX_PATH`, and `GITHUB_RUN_NUMBER` in CI and deploy scripts.

### 2.6 Docker
- Guideline 2.6 notes that Docker may not apply to embedded projects. Since this is a native C99 `open62541` application built with `CMake` and deployed with `scripts/deploy.sh`, Docker is not used here.

### 2.7 File Size Limit (Max 200 Lines per App File)
Every C application file is under 200 lines:
- `engine.c`: 198 lines (`engine.h`: 31)
- `ua_helpers.c`: 91 lines (`ua_helpers.h`: 15)
- `variables.c`: 81 lines (`variables.h`: 8)
- `main.c`: 78 lines
- `logic.c`: 70 lines (`logic.h`: 8)
- `config.c`: 59 lines (`config.h`: 19)
- `hierarchy.c`: 57 lines (`hierarchy.h`: 8)

*(Test and script files: `tests/test_week1.c` = 176 lines, `tests/test_week2.c` = 241 lines, `scripts/deploy.sh` = 88 lines, `scripts/rollback.sh` = 80 lines.)*

---

## 3. Git & Repository Management (Guidelines 3.1 – 3.4)

- **Branches:** `main` (release) and `dev` (integration).
- **Pull Requests Merged:**
  - **PR #1** (`feature/week1-core-ci` → `dev`): Initial C server, Node-RED dashboard, 12 tests, and CI.
  - **PR #2** (`dev` → `main`): Week 2 engine refactor, dynamic tuning, overload faults, and 30 tests.
  - **PR #3** (`ci/add-flawfinder-sast` → `dev`): Added `flawfinder` security scan and cleaned up logs.
  - **PR #4** (`feature/deploy-rollback` → `dev`): Added `deploy.sh` and `rollback.sh` scripts.
  - **Week 4 Docs & Release PRs:** Added UML, C4, Design Pattern docs, and this Final Report into `dev`, then merged `dev` → `main`.

---

## 4. Testing, Coverage & Security (Guidelines 4.1 – 4.7)

- **Unit Tests (`CTest`):** **30 / 30 passed (100%)**
  - `tests/test_week1.c`: 12 tests (config parsing, hierarchy, start/stop, fault lock, boundary target `0`).
  - `tests/test_week2.c`: 18 tests (pipeline rate, target auto-stop, every-10th rejection, counter reset guards, warnings, Assembly & Inspection overload faults, fault recovery, negative/zero clamping, `IDLE` draining).
- **Code Coverage (`gcovr`):** **94% line coverage (383 / 405 lines)**
  - `engine.c`: 100% (159/159)
  - `variables.c`: 100% (67/67)
  - `ua_helpers.c`: 100% (62/62)
  - `hierarchy.c`: 100% (33/33)
  - `config.c`: 80% (38/47)
  - `logic.c`: 64% (24/37)
- **Static Analysis (`cppcheck`):** **0 errors and 0 warnings** across all 7 C files.
- **Security SAST (`flawfinder`):** **0 high or critical findings** (level 3–5 = 0; 14 low-level informational notes at level 1–2 for bounded `fopen`, `char[]`, `atoi`, `strncpy`, and `%63s` `sscanf`).
- **Secret Scan (`gitleaks`):** **0 leaked secrets** found in the repository.

---

## 5. CI/CD & Deployment (Guidelines 5.1 – 5.6)

- **GitHub Actions (`.github/workflows/ci.yml`):** Automatically builds with `CMake`, runs all 30 tests, measures coverage (`gcovr`), runs `cppcheck`, `flawfinder`, and `gitleaks`, and saves all reports in `reports/` as downloadable CI artifacts on every PR and push to `dev` and `main`.
- **Deploy & Rollback (`scripts/deploy.sh`, `scripts/rollback.sh`):**
  - `deploy.sh` builds `factory_server`, saves a `.prev` backup of the old binary and `config.ini`, restarts the server, and checks that the process is running and port `4840` is open.
  - If the health check fails, `deploy.sh` automatically runs `rollback.sh` to restore the `.prev` version and verify port `4840` again.

---

## 6. Weekly Progress Summary (Guidelines 6.1 – 6.4)

- **Week 1 (`PR #1`):** Built the first modular OPC UA server, Node-RED dashboard, 12 unit tests, and GitHub Actions CI.
- **Week 2 (`PR #2`):** Split out the simulation engine (`engine.c`), added live station tuning, overload faults, warnings, and 18 more tests (30 total).
- **Week 3 (`PR #3`, `PR #4`):** Added `flawfinder` SAST to CI and wrote `deploy.sh` and `rollback.sh` with health checks.
- **Week 4 (This Report):** Added UML, C4 L1/L2, and Design Pattern docs, verified 94% coverage and clean scans, and merged everything cleanly into `dev` and `main`.
