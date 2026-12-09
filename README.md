# SDN Network Slice Setup Optimization

This project implements a **network slicing and service migration** demo based on:

- **RYU SDN controller**
- **northbound scripts**
- **REST API**
- **ComNetsEmu / Containernet**
- **Docker-based services**

The goal is to show how a controller can configure and update slice paths dynamically and how a northbound script can react to QoS degradation or to an environmental change (Link down).

**Quick start:** see [How to run](#how-to-run).

---

## Scenarios

The repository contains two final scenarios.

### Scenario 1 — QoS-aware migration under progressive congestion
A progressive background download is introduced in the **game slice**.  
The northbound logic monitors:

- game client latency
- timeout events
- bottleneck load on the main path

When congestion becomes persistent, the service is migrated from **h3** to **h4**, and the slice path is reprogrammed through the **RYU REST API**. 
At the same time, the **video slice** remains isolated and continues to show its uninterrupted streaming at constant bandwidth. 

### Scenario 2 — Link-failure failover with slice isolation
A **link-down** event is injected on the main path of the video service.  
The northbound logic detects service loss through the video client log and performs a failover from **h1** to **h2**.  
At the same time, the **game slice** remains isolated and continues to show its own slow latency.

So, the two scenarios together demonstrate:

- **slice creation**
- **slice isolation**
- **dynamic path reconfiguration**
- **service migration / failover**
- **statefulness**
- **reaction to environmental changes**

---

## Role of the main components

### 1. RYU SDN controller
RYU is the SDN control plane of the project.

Its tasks are:

- discover the OpenFlow switches
- maintain forwarding control
- receive REST requests from the northbound logic
- install or modify flow entries to realize the required network slices

The implementation relies on a RYU configuration compatible with:

- `ryu.app.simple_switch_13`
- `ryu.app.ofctl_rest`

### 2. Northbound scripts
The northbound logic is the “decision layer” of the project.

- `scenario1_qos.py` builds the topology, injects congestion, starts services and clients, and calls the QoS-oriented northbound monitor
- `scenario2_fault.py` builds the topology, injects a link failure, starts services and clients, and calls the failover-oriented northbound monitor
- `northbound_qos.py` decides when QoS degradation is persistent enough to trigger migration
- `northbound_fault.py` decides when service loss is persistent enough to trigger failover

### 3. REST API
The RYU REST API is used as the interface between the scenario logic and the controller.

The API client in `northbound_api.py` is used to:

- wait for switch discovery
- read port statistics
- add flow entries
- modify flow entries
- delete flow entries if needed

### 4. ComNetsEmu / Containernet / Docker
The virtual environment is built with **Containernet in ComNetsEmu**.

This makes it possible to have:

- Mininet-style hosts and switches
- Docker-based service nodes
- configurable links with bandwidth and delay

The migrated services run inside **Docker hosts**.

---

## Repository structure

- `scenario1_qos.py` — congestion scenario with QoS-aware migration
- `scenario2_fault.py` — link-failure scenario with failover
- `northbound_api.py` — REST helper for RYU
- `northbound_qos.py` — QoS monitor and migration trigger
- `northbound_fault.py` — service-loss monitor and failover trigger
- `slice_profiles.py` — OpenFlow slice profiles used for initial setup and failover
- `server.py` — stateful UDP service with counter/state handover
- `build_docker_images.sh` — helper that builds the Docker host image `dev_test_py3`
- `Dockerfile.host` — recipe of `dev_test_py3` (based on the ComNetsEmu image `dev_test`, adds `python3`, `iproute2`, `procps`)
- `run_ryu.sh` — helper to start RYU with REST support

---

## Ready-to-use virtual machine (optional)

To skip the installation of ComNetsEmu, RYU, Docker and the other dependencies, a pre-configured VirtualBox virtual machine is available as an `.ova` file:

- **Download:** [SDN-Network-Slice-Opt-UBUNTU-20.04.ova](https://unitn.bbs01.de/SDN-Network-Slice-Opt-UBUNTU-20.04.ova)
- **File size:** 9.5 GB
- **VM user / password:** `isa` / `unitn`

Import and start the VM:

1. Download the `.ova` file. 
2. In VirtualBox, choose **File → Import Appliance...**, select the `.ova` file and click **Next → Import**.
3. Start the VM and log in. The project is in `~/SDN-final`.
4. Open a terminal in that folder and follow [How to run](#how-to-run). If the Docker image `dev_test_py3` is already present in the VM, step 1 can be skipped.

Suggested VM resources: 4 GB of RAM and 2 CPU cores.

---

## Prerequisites

Typical requirements are:

- Python 3
- RYU
- Open vSwitch
- ComNetsEmu / Containernet
- Docker
- `iperf`
- the ComNetsEmu Docker base image `dev_test` (check with `sudo docker images | grep dev_test`)
- internet access for the first image build (`apt-get` runs inside `Dockerfile.host`)

The project also assumes that the controller REST API is reachable at:

- `127.0.0.1:8080`

and that OpenFlow switches connect to:

- `127.0.0.1:6653`

---

## How to run

### 1. Build the Docker image
Use the repository helper:

```bash
bash ./build_docker_images.sh
```

The helper builds the image `dev_test_py3` from `Dockerfile.host`, on top of the ComNetsEmu base image `dev_test`. This is the image used by the Docker hosts (`h1`, `h2` in scenario 2; `h3`, `h4` in scenario 1) in the final scripts. If `dev_test` is missing, the helper stops with an error message.

To check that the image is correct:

```bash
sudo docker run --rm dev_test_py3 sh -c 'which bash python3 iperf ss ip ps'
```

All six commands must print a path.

### 2. Clean up the environment
Before starting RYU, clear any leftover Mininet/Open vSwitch state and Containernet containers:

```bash
sudo mn -c ; sudo docker rm -f $(sudo docker ps -aq --filter "name=mn\.") 2>/dev/null || true
```

Run it **before** step 3: `sudo mn -c` also stops a running `ryu-manager`.

### 3. Start the RYU controller
In a **separate terminal**, start RYU with `simple_switch_13` and REST support, and leave it running.

For example, through the repository helper:

```bash
bash ./run_ryu.sh
```

or with the equivalent single command:

```bash
ryu-manager ryu.app.simple_switch_13 ryu.app.ofctl_rest
```

### 4. Run a scenario

```bash
sudo python3 scenario1_qos.py
```

or

```bash
sudo python3 scenario2_fault.py
```

`scenario2_fault.py` also accepts two optional flags:

- `-man` — manual mode: the link failure is not injected automatically. Trigger it from another terminal with `echo "failmain" | sudo tee /tmp/scenario2_trigger.txt >/dev/null` and restore the link with `echo "restoremain" | sudo tee /tmp/scenario2_trigger.txt >/dev/null`
- `-pingall` — runs `pingall` before the dashboard starts

```bash
sudo python3 scenario2_fault.py -man -pingall
```

### Switching scenarios or after a crash
To run scenario 2 after scenario 1:

1. When scenario 1 ends, leave the Mininet CLI:
   ```bash
   exit
   ```
2. Run the cleanup command again:
   ```bash
   sudo mn -c ; sudo docker rm -f $(sudo docker ps -aq --filter "name=mn\.") 2>/dev/null || true
   ```
3. Restart RYU in its terminal (the cleanup stops it):
   ```bash
   bash ./run_ryu.sh
   ```
4. Launch scenario 2:
   ```bash
   sudo python3 scenario2_fault.py
   ```

Do the same after an interrupted run (Ctrl+C, crash): cleanup, restart RYU, then launch the scenario. The cleanup removes the leftover Mininet/Open vSwitch state and the Docker containers created by Containernet (`mn.*`), without touching other containers or images.

---

## Scenario 1 — QoS-aware service migration

### Topology
The first scenario uses:

- `g1` → service client
- `d1` → background download client
- `h5` → file/download server
- `v1` → video client
- `h1` → video server
- `h3` → main service instance
- `h4` → backup service instance
- `s1`, `s2`, `s3`, `s4` → OpenFlow switches

The path between `s1` and `s2` is the bottleneck path, while the alternative route through `s3` is used after migration.

### Workflow
1. The topology is created and the initial slice flows are configured.
2. The main UDP stateful service starts on `h3`.
3. A game client on `g1` periodically measures:
   - service counter continuity
   - response latency
4. A background traffic generator on `d1` starts a **progressive ramp-up in traffic** toward `h5`.
5. The northbound QoS monitor reads:
   - latency from `/tmp/client.log`
   - load from the bottleneck port stats
6. When latency degradation and load persist, the service is migrated to `h4`.
7. The flow on `s1` is modified so that traffic is redirected from the old path to the backup path.

### Sequence Diagram
![Sequence Diagram](Sequence-Diagram-Scenario1.png)
You can download the [SVG](Sequence-Diagram-Scenario1.svg) version.

This scenario implements the idea of **dynamic re-allocation of a service under QoS degradation**.  

---

## Scenario 2 — Link-failure failover with slice isolation

### Topology
The second scenario uses:

- `v1` → video client
- `g1` → game client
- `h3` → game server
- `h1` → main service instance
- `h2` → backup service instance
- `s1`, `s2`, `s3`, `s4` → OpenFlow switches

The main video path initially goes through `s4`, while the backup path is pre-installed through `s3`.

### Workflow
1. The topology is created and initial slice flows are configured.
2. The main stateful service starts on `h1`.
3. The video client continuously polls the service and updates `/tmp/video_cnt.log`.
4. The game slice generates independent latency measurements in `/tmp/game_lat.log`.
5. A separate UDP video bandwidth stream is generated to show traffic on the active video slice.
6. After a delay, the script forces the link `s1`–`s4` **down**.
7. The northbound fault monitor detects consecutive service timeouts.
8. The backup service starts on `h2`.
9. The flow on `s1` is modified to redirect the video slice toward `s3`.
10. The dashboard switches from `H1_MAIN` to `H2_BACKUP`.

In this scenario the environmental change is a **link failure**, and the northbound logic reacts by restoring service continuity through failover.

### Sequence Diagram
![Sequence Diagram](Sequence-Diagram-Scenario2.png)
You can download the [SVG](Sequence-Diagram-Scenario2.svg) version.

---

## Slice logic

The slicing behavior is defined in `slice_profiles.py`.

### QoS scenario
The initial profile creates:

- a client/service slice for the migrated UDP service
- a download slice for background traffic
- a separate video slice

The failover profile changes the forwarding rule so the service traffic is sent toward the backup path.

### Link down scenario
The initial profile creates:

- a video/service slice on the main path through `s4`
- a backup path already available through `s3`
- a separate game slice through `s2`

The failover profile updates only the entry needed to redirect the video traffic to the backup path.

---

## Northbound script decision logic

### QoS monitor
`northbound_qos.py` evaluates:

- latency samples
- timeout events
- bottleneck load

The migration is triggered only when the violation is persistent, not on a single bad sample.  

### Link down monitor
`northbound_fault.py` evaluates:

- consecutive `TIMEOUT` samples from the video client
- main-path traffic measurements

The migration is triggered only after the service loss persists for a short hold-down interval.

---

## Dashboard output

Both scenarios print a real-time textual dashboard.

### Scenario 1 dashboard shows
- active service host (`H3_MAIN` / `H4_BACKUP`)
- state (`OK`, `WARNING`, `CONGESTION!`, `MIGRATING...`, `REROUTING...`)
- service counter
- latency
- bottleneck load
- background download bandwidth
- video slice bandwidth

![Scenario 1](scenario1.png)

### Scenario 2 dashboard shows
- active service host (`H1_MAIN` / `H2_BACKUP`)
- state (`OK`, `LINK DOWN`, `SERVICE LOSS`, `MIGRATING...`, `REROUTING...`)
- video service counter
- active video path bandwidth
- game latency

![Scenario 2](scenario2.png)

---

## Expected results

### Scenario 1
You should observe:

- normal low latency at the beginning
- progressive load increase due to background traffic
- `WARNING` and then `CONGESTION!`
- service migration from `h3` to `h4`
- dashboard continuity of the service counter after migration

### Scenario 2
You should observe:

- normal service operation on `h1`
- a forced `LINK DOWN`
- `SERVICE LOSS`
- backup activation on `h2`
- rerouting of the video slice
- service continuity restored on the backup node

---

## Verification commands

When a scenario ends, the script drops into the Mininet CLI (`mininet>`). The commands below prove, step by step, what happened in the network. Run each one at the `mininet>` prompt.

### Scenario 1 (`scenario1_qos.py`) — QoS migration `h3 → h4`

At the end of the scenario the service has moved from `h3` (via `s2`, 1.5 Mbps bottleneck) to `h4` (via `s3`, 100 Mbps link), keeping the same virtual IP `10.0.0.12`.

| Goal | Command (`mininet>`) | Expected result |
|---|---|---|
| 1. OpenFlow reprogramming on `s1` | `sh ovs-ofctl -O OpenFlow13 dump-flows s1 \| grep priority=30000` | The rule `in_port=1, nw_dst=10.0.0.12` now points to `output:5` (towards `s3`) instead of `output:4` (`s2`). Download traffic (`nw_dst=10.0.0.55`) stays on `output:4` and video (`nw_dst=10.0.2.100`) on `output:6`. |
| 2. Traffic actually flowing on the backup path (`s3`) | `sh ovs-ofctl -O OpenFlow13 dump-flows s3 \| grep priority=30000` | Run it twice, 2–3 seconds apart: the `n_packets` counters on the rules for `10.0.0.12` and `10.0.0.1` grow in real time. |
| 3. Stateful migration (`h3 → h4`) | `h3 cat /tmp/h3_service.log`<br>`h4 cat /tmp/h4_service.log` | `h3` shows `[h3] stopped with counter=N`; `h4` shows `[h4] received initial state N` and `[h4] serving on 0.0.0.0:8888, counter=N`. The state travels over the sync link `192.168.0.12 ↔ 192.168.0.13`. |
| 4. Service active only on the backup node | `h3 ss -lun \| grep 8888`<br>`h4 ss -lun \| grep 8888` | Empty output on `h3` (stopped); UDP port 8888 listening on `h4` (active). |
| 5. Counter continuity and latency recovery | `g1 tail -n 5 /tmp/custom_client.stdout` | Continuous `CNT:<increasing>\|LAT:~20-25ms` lines with no `TIMEOUT` (below the 60 ms threshold). |
| 6. Connectivity to the migrated VIP | `g1 ping -c 4 10.0.0.12` | 0% packet loss, RTT around 20 ms (the `s1–s3` link adds 10 ms per direction). |
| 7. Video slice isolation and continuity | `v1 ping -c 4 10.0.2.100`<br>`sh ovs-ofctl -O OpenFlow13 dump-flows s4 \| grep priority=30000` | 0% packet loss between `v1` and `h1`; on `s4` the `n_packets`/`n_bytes` counters confirm the UDP stream is active on its dedicated path. |
| 8. L3 isolation between game and video slices | `g1 ping -c 2 10.0.2.100` | `Network is unreachable`: the two slices use separate subnets and paths. |

The same flow information can also be read from the RYU REST API, which shows the active rule (`OUTPUT:5`) straight from the controller:

```bash
sh curl -s http://127.0.0.1:8080/stats/flow/1 | python3 -c "import sys,json; [print(f['match'], f['actions'], f['packet_count']) for f in json.load(sys.stdin)['1'] if '10.0.0.12' in str(f['match'])]"
```

### Scenario 2 (`scenario2_fault.py`) — link-failure failover `h1 → h2`

At the end of the scenario the `s1–s4` link is down, the video service (VIP `10.0.0.12`) has moved from `h1` to `h2` through `s3`, and the game slice (`g1 10.0.1.1 ↔ h3 10.0.1.100` via `s2`) was never interrupted.

| Goal | Command (`mininet>`) | Expected result |
|---|---|---|
| 1. Failure on the `s1–s4` link | `sh ip link show s1-eth6` | Interface `s1-eth6` is `state DOWN` (quicker to read than Mininet's `links`). |
| 2. OpenFlow reprogramming on `s1` | `sh ovs-ofctl -O OpenFlow13 dump-flows s1 \| grep priority=30000` | The rule `in_port=1, nw_dst=10.0.0.12` moved from `output:6` (`s4`) to `output:5` (`s3`). The game slice rule (`in_port=2, nw_dst=10.0.1.100`) is unchanged on `output:4` (`s2`). |
| 3. Video traffic diverted to `s3` | `sh ovs-ofctl -O OpenFlow13 dump-flows s3 \| grep priority=30000` | Run it again after 2–3 seconds: `n_packets` grows for both the control traffic (port 8888) and the iperf video stream (port 9997) towards `h2`. |
| 4. Stateful migration (`h1 → h2`) | `h1 cat /tmp/h1_service.log`<br>`h2 cat /tmp/h2_service.log` | `h1` shows `[h1] stopped with counter=N`; `h2` shows `[h2] received initial state N` and `[h2] serving on 0.0.0.0:8888, counter=N`. |
| 5. Service active only on `h2` | `h1 ss -lun \| grep 8888`<br>`h2 ss -lun \| grep 8888` | Empty output on `h1`; UDP port 8888 open and listening on `h2`. |
| 6. Video service continuity after failover | `v1 tail -n 5 /tmp/video_client.stdout`<br>`v1 ping -c 4 10.0.0.12` | The counter keeps increasing (no `TIMEOUT` after the failover) and 0% packet loss to the VIP `10.0.0.12` with RTT around 20 ms. |
| 7. Game slice isolation during/after the failure | `g1 tail -n 10 /tmp/game_client.stdout`<br>`g1 ping -c 4 10.0.1.100` | Steady latencies (~20 ms) with no `TIMEOUT` in the game client history and 0% packet loss towards `h3`. |
| 8. Game traffic isolated on `s2` and L3 separation | `sh ovs-ofctl -O OpenFlow13 dump-flows s2 \| grep priority=30000`<br>`v1 ping -c 2 10.0.1.100` | Active counters on `s2` for `10.0.1.1 ↔ 10.0.1.100`; the ping from `v1` to `h3` fails (`Network is unreachable`). |

### Short demo walkthrough (~90 seconds per scenario)

**Scenario 1 — QoS migration `h3 → h4`**

1. **SDN reprogramming on `s1`** — `sh ovs-ofctl -O OpenFlow13 dump-flows s1 | grep priority=30000`.
   Once the northbound monitor saw persistent congestion on the `s1–s2` bottleneck (latency above 60 ms and load above threshold), it used the RYU REST API to modify a single flow entry on `s1`: traffic from `g1` to the service VIP `10.0.0.12` no longer leaves on port 4 towards `s2` but on port 5 towards `s3`. Download traffic stays on port 4 and video on port 6.
2. **Stateful counter migration** — `h3 cat /tmp/h3_service.log`, then `h4 cat /tmp/h4_service.log`.
   The service is not restarted from zero: on migration `h3` receives SIGTERM and sends its last counter value to `h4` over the dedicated sync link (`192.168.0.12–192.168.0.13`). The two logs show that the counter `h3` stopped at is exactly the initial state received by `h4`.
3. **Active node switch and performance recovery** — `h3 ss -lun | grep 8888`, `h4 ss -lun | grep 8888`, then `g1 tail -n 5 /tmp/custom_client.stdout`.
   Only the backup container `h4` answers on UDP 8888 and `h3` is off. The client log on `g1` shows the counter still growing without reset and latency back to about 20 ms, the nominal delay of the backup path via `s3`.
4. **Video slice isolation** — `v1 ping -c 3 10.0.2.100`, then `g1 ping -c 2 10.0.2.100`.
   The video slice between `v1` and `h1` on `s4` stays reachable and was affected neither by the download nor by the migration. Pinging the video server from `g1` fails: the slices are isolated both in addressing and in the data plane.

**Scenario 2 — link-failure failover `h1 → h2`**

1. **Failure on the primary link `s1–s4`** — `sh ip link show s1-eth6`.
   The `s1–s4` link was brought down as an environmental fault. Interface `s1-eth6` is DOWN, which isolated the primary instance `h1` and caused consecutive timeouts on the video client.
2. **OpenFlow cutover on `s1` and traffic on `s3`** — `sh ovs-ofctl -O OpenFlow13 dump-flows s1 | grep priority=30000`, then `sh ovs-ofctl -O OpenFlow13 dump-flows s3 | grep priority=30000`.
   The northbound module detected the service loss from the client log and updated the flow entry on `s1` through the REST API: video traffic to `10.0.0.12` moved from port 6 to port 5, using the backup path on `s3` that was pre-installed to speed up recovery. The packet counters on `s3` confirm traffic now takes the new path.
3. **State handover `h1 → h2` and service recovery** — `h1 cat /tmp/h1_service.log`, `h2 cat /tmp/h2_service.log`, then `v1 tail -n 5 /tmp/video_client.stdout`.
   Even after a failure the failover keeps the application state: `h1` transferred its last counter to `h2` over the dedicated sync channel. On the video client `v1`, after the short timeouts caused by the failure, the counter sequence resumes without restarting from zero.
4. **Game slice unaffected** — `g1 tail -n 8 /tmp/game_client.stdout`, `g1 ping -c 3 10.0.1.100`, then `v1 ping -c 2 10.0.1.100`.
   The game slice between `g1` and `h3`, routed via `s2`, never noticed the failure: no timeouts in its measurement history and constant latency. The cross ping from `v1` to `h3` confirms the two slices are separated.

---

## Final remarks

This implementation combines:

- **network slicing**
- **service state transfer**
- **northbound monitoring**
- **REST-based reconfiguration**
- **scripted environmental changes**
- **real-time dashboard feedback**


