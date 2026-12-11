# Design Patterns

## 1. Primary Pattern: Finite State Machine (FSM / State Pattern)

- **Where implemented:** `engine.h` (`EngineState`) and `engine.c` (`engine_init`, `engine_start`, `engine_stop`, `engine_apply_fault`, `engine_reset_fault`, `engine_reset_counters`, `engine_step`).
- **Why it is needed:** An industrial production line cannot permit arbitrary operations in any order. Safety interlocks require strict, deterministic state transitions:
  1. Starting (`engine_start`) is rejected (`UA_STATUSCODE_BADINVALIDSTATE`) if `in_fault == true`, `FaultInjection` (`2009`) is `1..3`, or `ProductionTarget` (`2002`) `<= 0`.
  2. Resetting a fault (`engine_reset_fault`) is rejected unless `FaultInjection == 0`.
  3. Resetting counters (`engine_reset_counters`) is rejected while `is_running == true`.
  4. Housing overflow in `AssemblyStation` (`asm_housing > asm_cap`) or `InspectionStation` (`insp_housing > insp_cap`) immediately transitions the line into `FAULT`, stops all stations, activates `AlarmActive` (`2007`), and freezes counters until cleared.
  5. When draining the final batch items (`rem == 0` while buffers still contain in-flight work), `FeedingStation` transitions to `IDLE` while downstream stations finish processing up to `ProductionTarget`.

```plantuml
@startuml
title Finite State Machine (engine.c)

[*] --> STOPPED : engine_init()

state STOPPED {
  STOPPED : is_running = false
  STOPPED : in_fault = false
  STOPPED : ProductionRate = 0.0
}

state RUNNING {
  RUNNING : is_running = true
  RUNNING : in_fault = false
  RUNNING : pipeline step (Feeding -> Assembly -> Inspection)
  RUNNING : FeedingStation enters IDLE when remaining == 0 while draining
}

state FAULT {
  FAULT : is_running = false
  FAULT : in_fault = true
  FAULT : AlarmActive = true
  FAULT : Faulted station (1..3) = FAULT; others = STOPPED
}

STOPPED --> RUNNING : engine_start()\n[FaultInjection == 0 && Target > 0]
RUNNING --> STOPPED : engine_stop()\nor [total_produced >= Target]
STOPPED --> STOPPED : engine_reset_counters()\n[clears batch counters]

RUNNING --> FAULT : fault_monitor_cb -> engine_apply_fault(1..3)\nor overload (housing > capacity)
STOPPED --> FAULT : fault_monitor_cb -> engine_apply_fault(1..3)

FAULT --> STOPPED : engine_reset_fault()\n[FaultInjection == 0]
@enduml
```

---

## 2. Secondary Pattern: Callback / Observer Pattern

- **Where implemented:** `logic.c` (`initialize_production_logic`).
- **How it works:** Rather than polling network sockets manually in `engine.c`, `logic.c` registers function pointers (callbacks) with the `open62541` event loop:
  - **Method Callbacks:** `start_line_method`, `stop_line_method`, `reset_fault_method`, `reset_counters_method` bound to OPC UA method nodes `4001`–`4004`.
  - **Repeated Timer Callbacks:** `fault_monitor_cb` (`1000 ms`) and `production_loop_cb` (`500 ms`).
- **Purpose:** Decouples OPC UA protocol dispatch from the pure simulation engine (`engine.c`), enabling `engine.c` to be tested directly without running a blocking network loop (`tests/test_week2.c`).

---

## 3. Why OOP Inheritance Patterns Are Not Used

Classic object-oriented patterns rely on classes, vtables, and heap dispatch. In a deterministic embedded **C99** server with a fixed 3-station topology and a strict **200-line per-file** constraint, representing state as a flat `EngineState` struct with explicit guarded transition functions and `open62541` function-pointer callbacks provides equivalent separation of concerns with zero heap allocation overhead and static type safety.
