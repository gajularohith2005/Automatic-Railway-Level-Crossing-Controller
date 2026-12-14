# 🚂 Automatic Railway Level Crossing Controller

A small Verilog FSM with one job: **never leave a road open while a train is coming.**

It closes the gate *before* the train arrives, keeps it shut until every train has actually cleared, and locks itself into a safe state if the sensors ever report something that shouldn't be physically possible.

Built for the **Online Internship on Analog and Digital VLSI Design Flow** (NIT Calicut × NIELIT), going from spec all the way through RTL, self-checking simulation, and gate-level synthesis.

<img width="1438" height="868" alt="crossing_overview" src="https://github.com/user-attachments/assets/410c7517-f1c1-4a97-9609-e6c68e24122d" />


---

## The idea in 30 seconds

```
   sensor_in ──▶ WARNING ──▶ GATE_CLOSING ──▶ TRAIN_PASS ──┐
      ▲          (yellow,      (red, motor      (red, gate   │ last train
      │           buzzer)       closing)         closed)     │ leaves
      │                                                      ▼
    IDLE ◀──────────────────────────────────────── GATE_OPENING
  (green)                                           (red, motor opening)

  impossible sensor sequence, from anywhere ──▶ FAULT (latched until reset)
```

| State | Road signal | Gate | Buzzer | Lamp |
|---|---|---|---|---|
| `IDLE` | 🟢 green | open | off | off |
| `WARNING` | 🟡 yellow | open | on | flashing |
| `GATE_CLOSING` | 🔴 red | closing | on | flashing |
| `TRAIN_PASS` | 🔴 red | closed | on | flashing |
| `GATE_OPENING` | 🔴 red | opening | on | flashing |
| `FAULT` | 🔴 red | holds | on | steady on |

### Details that make it behave like a real crossing

- **Counts trains.** Two trains back to back? The gate stays down until *both* have left, not just the first one.
- **Reverses if needed.** A new train shows up while the gate is opening, and it goes straight back to closing.
- **Fails safe.** An exit with no entry, an exit before the gate is closed, or both sensors firing together in idle all trigger `FAULT`. Unknown state encodings fall into `FAULT` too.
- **Safe by default.** Outputs default to road red, so any gap in the logic lands on the safe side.
- **Clean inputs.** Sensors go through a synchroniser and an edge detector, so a long-held sensor only counts as one event.
- <img width="2547" height="923" alt="fsm_state_diagram" src="https://github.com/user-attachments/assets/f5000b2a-043f-4b26-b133-4c501187a975" />


---

## Quick start

```bash
git clone https://github.com/<your-username>/<repo-name>.git
cd <repo-name>

make sim      # compile + run the self-checking testbench
make wave     # same, plus regenerate the waveform PNG (needs matplotlib)
make synth    # Yosys synthesis + gate-level schematic
```

You'll need [Icarus Verilog](https://steveicarus.github.io/iverilog/); `make synth` also needs [Yosys](https://github.com/YosysHQ/yosys) and Graphviz.

The three timing parameters (`WARN_CYCLES`, `CLOSE_CYCLES`, `OPEN_CYCLES`) are set per instance, so you can match them to your gate hardware:

```verilog
level_crossing_controller #(
    .WARN_CYCLES(8), .CLOSE_CYCLES(8), .OPEN_CYCLES(8)
) crossing (
    .clk(clk), .rst_n(rst_n),
    .sensor_in(sensor_in), .sensor_out(sensor_out),
    .gate_close(gate_close), .gate_open(gate_open),
    .buzzer(buzzer), .warning_lamp(warning_lamp),
    .road_red(road_red), .road_yellow(road_yellow), .road_green(road_green)
);
```

---

## Ports

| Signal | Dir | Description |
|---|---|---|
| `clk` | in | System clock |
| `rst_n` | in | Active-low reset (async assert) |
| `sensor_in` | in | Train entered the approach section (rising edge) |
| `sensor_out` | in | Train left the crossing (rising edge) |
| `gate_close` / `gate_open` | out | Gate motor direction, never both at once |
| `buzzer` | out | Audible warning |
| `warning_lamp` | out | Flashing lamp, steady in `FAULT` |
| `road_red` / `road_yellow` / `road_green` | out | Road signal, exactly one active at all times |

---

## Verification

The testbench is self-checking: it prints `PASS`/`FAIL` for every check and ends with a summary. A background monitor also runs for the whole simulation and flags any cycle where:

- the road is green while the buzzer or gate motor is active
- the gate is driven open and closed at once
- the road signal is not exactly one-hot

| # | Scenario |
|---|---|
| 1 | Reset puts the system in idle |
| 2 | Normal crossing, from first warning to road green |
| 3 | Two trains back to back |
| 4 | Exit sensor with no entry → `FAULT`, latched, cleared by reset |
| 5 | Reset in the middle of a crossing |
| 6 | Both sensors fire together in idle → `FAULT` |
| 7 | Exit before the gate has closed → `FAULT` |
| 8 | New train while the gate is opening → gate reverses |

Result: **19 checks, 0 errors**. See [`sim/simulation_log.txt`](sim/simulation_log.txt).

---

## Synthesis

Synthesised with Yosys (`proc; fsm; opt; abc` to generic gates). Full log in [`synthesis/reports/yosys_synthesis.log`](synthesis/reports/yosys_synthesis.log), netlist in [`synthesis/level_crossing_netlist.v`](synthesis/level_crossing_netlist.v).

| Resource | Count |
|---|---|
| Total cells | 140 |
| Flip-flops | 22 |
| Combinational gates | 118 |

Gate-level schematic: [`synthesis/schematics/gate_level_schematic.png`](synthesis/schematics/gate_level_schematic.png)

---

## Repo layout

```
rtl/        level_crossing_controller.v      synthesizable FSM
tb/         tb_level_crossing_controller.v   self-checking testbench
sim/        simulation log, waveform plotter, waveform PNG
synthesis/  Yosys log, gate-level netlist, schematic
assets/     internship logos
Makefile    sim / wave / synth / clean
```

---

## Author

**Gajula Rohith**, final-year ECE at VIT-AP University, focused on VLSI and semiconductor technology.
Open to VLSI and semiconductor internship and entry-level roles. Issues and suggestions are welcome.

---


⭐ If this helped you, a star is always appreciated.
