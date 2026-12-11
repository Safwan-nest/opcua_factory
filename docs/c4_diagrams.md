# C4 Architecture Diagrams (Level 1 & Level 2)
Document contains C4 L1 System Context and L2 Container diagrams.

---

## 1. C4 L1 — System Context Diagram

```plantuml
@startuml
!include https://raw.githubusercontent.com/plantuml-stdlib/C4-PlantUML/master/C4_Context.puml

title C4 L1 System Context Flowchart — OPC UA Factory Simulation

Person(operator, "Factory Operator", "Controls the production line by adjusting station parameters, injecting and resetting faults, and monitors live variables.")

System(opcua_system, "OPC UA Automated Manufacturing System", "Simulates a 3-station manufacturing line (Feeding, Assembly, Inspection Station) over OPC UA with an interactive web dashboard (Node-RED).")

System_Ext(config_file, "config.ini", "External configuration file that feeds host, port, cycle interval, default target, speeds, and housing capacities.")
System_Ext(event_log, "events.log", "Event log file storing production lifecycle, quality, and fault records.")

Rel(operator, opcua_system, "Operates line, tunes parameters, and monitors alarms", "Web Dashboard (HTTP)")
Rel(opcua_system, config_file, "Reads startup parameters from", "Local File I/O")
Rel(opcua_system, event_log, "Appends production & fault events to", "Local File I/O")

SHOW_LEGEND()
@enduml
```

---

## 2. C4 L2 — Container Diagram



```plantuml
@startuml
!include https://raw.githubusercontent.com/plantuml-stdlib/C4-PlantUML/master/C4_Container.puml

title Container Diagram (C4 Level 2) — OPC UA Factory Simulation

Person(operator, "Factory Operator / Plant Engineer", "Uses the Node-RED dashboard UI to control and monitor the production line.")

System_Boundary(opcua_system, "OPC UA Automated Manufacturing System") {
    Container(nodered, "Node-RED Dashboard & OPC UA Client", "Node-RED (node-red/flows.json)", "Provides 5-group operator UI, triggers OPC UA methods (4001-4004), writes target/tuning/fault nodes, and subscribes to telemetry.")
    Container(server, "OPC UA Factory Server", "C99 / open62541 (factory_server)", "Exposes Factory01 address space (1000-3208), executes 500ms simulation FSM and 1000ms fault monitor, and enforces safety interlocks.")
    ContainerDb(config, "Startup Configuration", "INI File (config.ini)", "Stores hostname, port (4840), default_target, conveyor_speed, cycle times, and station housing capacities.")
    ContainerDb(logs, "Production Event Log", "Append Log (events.log)", "Stores timestamped PRODUCTION_START, PRODUCTION_STOP, PRODUCT_COMPLETED, PRODUCT_REJECTED, and STATION_FAULT entries.")
}

Rel(operator, nodered, "Controls production & inspects status/alarms", "HTTP / Browser")
Rel(nodered, server, "Reads/writes nodes (2001-3208), subscribes, calls methods (4001-4004)", "OPC UA Binary TCP (opc.tcp://127.0.0.1:4840)")
Rel(server, config, "Loads initial defaults at startup via config.c", "File Read")
Rel(server, logs, "Appends lifecycle, item, and fault logs via ua_helpers.c", "File Append")

SHOW_LEGEND()
@enduml
```
