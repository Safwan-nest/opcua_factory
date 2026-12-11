# UML Diagrams — OPC UA Automated Manufacturing Production Line

This document provides the UML diagrams required under Engineering Knowledge Guideline **2.1**, representing the implemented C99 (`open62541`) OPC UA server and Node-RED client dashboard.

> Paste any `plantuml` block below directly into [PlantUML Web Server](https://www.plantuml.com/plantuml) to render it.

---

## 1. UML Use-Case Diagram

### Actors & Scope
- **Factory Operator:** Starts/stops the line, sets the batch production target, monitors live station telemetry/alarms, resets cleared faults, and resets counters when stopped.

- **Plant Engineer:** Inherits all operator actions and additionally tunes conveyor speed/station cycle times/housing capacities, injects test faults (`FaultInjection = 1..3`), configures startup defaults (`config.ini`), and inspects `events.log`.

```plantuml
@startuml
left to right direction
skinparam packageStyle rectangle

actor "Factory Operator" as Operator
actor "Plant Engineer" as Engineer

rectangle "OPC UA Automated Manufacturing System" {
  usecase "Start / Stop Production Line\n(StartLine / StopLine)" as UC1
  usecase "Set Production Target\n(Node 2002)" as UC2
  usecase "Monitor Live Counters, Rate & Station States" as UC3
  usecase "View Efficiency Warnings & Alarms\n(Nodes 2007, 2008, 2010)" as UC4
  usecase "Tune Station Speeds & Housing Capacities\n(Nodes 3003, 3103-3104, 3205-3206)" as UC5
  usecase "Inject Manual Station Fault\n(FaultInjection 2009 = 1..3)" as UC6
  usecase "Reset Fault & Clear Alarm\n(ResetFault 4003)" as UC7
  usecase "Reset Batch Counters\n(ResetCounters 4004)" as UC8
  usecase "Configure Startup Defaults\n(config.ini)" as UC9
  usecase "Review Production Event Logs\n(events.log)" as UC10
}

Operator --> UC1
Operator --> UC2
Operator --> UC3
Operator --> UC4
Operator --> UC7
Operator --> UC8

Engineer --|> Operator
Engineer --> UC5
Engineer --> UC6
Engineer --> UC9
Engineer --> UC10

UC6 ..> UC4 : <<triggers>>
UC5 ..> UC4 : <<may trigger overload/warning>>
@enduml
```

---

## 2. UML Sequence Diagram

### Runtime Flow Covered
1. **Line Start (`StartLine`, Node `4001`):** Guard validation (`in_fault`, `FaultInjection`, `ProductionTarget > 0`) and state transition to `RUNNING`.

2. **Periodic Production Step:** Reads live station parameters, advances `FeedingStation -> AssemblyStation -> InspectionStation` queues, enforces housing capacity overload protection, logs completed/rejected products (every 10th item rejected), computes bottleneck `ProductionRate` (`units/min`), and updates efficiency warnings.

3. **Fault Detection & Recovery (`fault_monitor_cb`, `ResetFault`, Node `4003`):** Detects `FaultInjection` `1..3`, locks the line in `FAULT`, and requires `FaultInjection == 0` before `ResetFault` restores `STOPPED`.

```plantuml
@startuml
actor "Factory Operator" as Op
participant "Node-RED Dashboard\n(node-red/flows.json)" as NR
participant "OPC UA Server\n(logic.c / open62541)" as Server
participant "Simulation Engine\n(engine.c)" as Engine
participant "Address Space & Log\n(ua_helpers.c / events.log)" as Store

Op -> NR : Click "Start Line"
NR -> Server : Call Method StartLine (ns=1;i=4001)
Server -> Engine : engine_start(server, &g_engine)
Engine -> Store : read_int32(FaultInjection=2009, ProductionTarget=2002)

alt in_fault OR FaultInjection in 1..3 OR ProductionTarget <= 0
  Engine --> Server : UA_STATUSCODE_BADINVALIDSTATE
  Server --> NR : Method Error
else Valid Preconditions
  Engine -> Store : update_string(2001, 3001, 3101, 3201 = "RUNNING")
  Engine -> Store : log_event("PRODUCTION_START")
  Engine --> Server : UA_STATUSCODE_GOOD
  Server --> NR : Line Started
end

loop Every 500 ms (production_loop_cb)
  Server -> Engine : engine_step(server, &g_engine, 0.5)
  Engine -> Store : Read Target (2002), Rates & Capacities (3003..3207)
  Engine -> Engine : Advance Feeding -> Assembly -> Inspection queues

  alt asm_housing > asm_cap OR insp_housing > insp_cap
    Engine -> Store : Set FAULT, AlarmActive=true (2007), FaultMessage (2008)
    Engine -> Store : log_event("STATION_FAULT")
  else Normal Cycle
    Engine -> Store : Sync counters (2003..2005, 3002..3207), ProductionRate (2006)
    Engine -> Store : update_rate_warnings() -> 2010, 3004, 3106, 3208
    Engine -> Store : log_event("PRODUCT_COMPLETED / PRODUCT_REJECTED")
  end
  Store --> NR : OPC UA Subscriptions (2001..2010) & Poll Reads (3001..3208)
end

loop Every 1000 ms (fault_monitor_cb)
  Server -> Store : read_int32(FaultInjection=2009)
  alt FaultInjection in 1..3 and changed
    Server -> Engine : engine_apply_fault(server, &g_engine, fault_inj)
    Engine -> Store : Set Line & Station FAULT, AlarmActive=true
  end
end

Op -> NR : Write FaultInjection (2009) = 0 & Click "Reset Fault"
NR -> Server : Call Method ResetFault (ns=1;i=4003)
Server -> Engine : engine_reset_fault(server, &g_engine)
Engine -> Store : Clear Fault, AlarmActive=false, State="STOPPED"
@enduml
```
