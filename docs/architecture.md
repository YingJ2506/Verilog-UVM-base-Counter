# Architecture - Counter UVM (v1.0 Module-Based)

## System Overview

```
                        ┌──────────────────────────────────────────────┐
                        │                  top_tb                      │
                        │                                              │
                        │  ┌────────────┐      ┌───────────────────┐  │
                        │  │ trans_pool │◀─────│ counter_driver    │  │
                        │  │ (factory)  │      │  en / mode        │  │
                        │  └────────────┘      └─────────┬─────────┘  │
                        │                                │            │
                        │  ┌─────────────────────────────▼─────────┐  │
                        │  │        counter_environment            │  │
                        │  │  ┌──────────────┐  ┌───────────────┐  │  │
                        │  │  │ sequence     │  │ monitor       │  │  │
                        │  │  │ start/done   │  │ delay pipeline│  │  │
                        │  │  └──────┬───────┘  └───────┬───────┘  │  │
                        │  │         │ handshake        │ observed │  │
                        │  └─────────┼──────────────────┼──────────┘  │
                        │            │                  │             │
                        │            ▼                  ▼             │
                        │       ┌──────────────────────────┐          │
                        │       │      counter_dut         │          │
                        │       │  up/down, wrap, async rst│          │
                        │       └──────────────────────────┘          │
                        │                        │                    │
                        │                        ▼                    │
                        │              ┌───────────────────┐          │
                        │              │   scoreboard      │          │
                        │              │ predict + compare │          │
                        │              └───────────────────┘          │
                        └──────────────────────────────────────────────┘
```

---

## DUT: `counter_dut`

### Interface

| Signal | Direction | Width | Description |
|--------|-----------|-------|-------------|
| `clk` | input | 1 | Clock, 10 ns period in TB |
| `rst_n` | input | 1 | Asynchronous active-low reset |
| `en` | input | 1 | Count enable |
| `mode` | input | 1 | `1` = up, `0` = down |
| `count_out` | output | `WIDTH` (8) | Current count |

### Behavior

| `en` | `mode` | Next `count_out` |
|------|--------|------------------|
| 0 | x | hold |
| 1 | 1 | `count_out + 1`, wrap `MAX_COUNT → 0` |
| 1 | 0 | `count_out - 1`, wrap `0 → MAX_COUNT` |

`MAX_COUNT = (2**WIDTH) - 1 = 255` for the default 8-bit configuration.

---

## Verification Components (Module-Based UVM Mapping)

| Module | UVM Concept | Responsibility |
|--------|-------------|----------------|
| `counter_transaction` | sequence item + factory | Pool of randomized `en` / `mode` values; `get_transaction()` allocates a new item |
| `counter_sequence` | sequence + sequencer | Runs 15 iterations; issues `start_driving`, waits `driving_done`, then raises `sequence_done` |
| `counter_driver` | driver | Fetches one item from `top_tb.trans_pool`; drives `en` / `mode`; pulses `driving_done` |
| `counter_monitor` | monitor | Pipelines `en` / `mode` / `count_out` one stage; forwards observed data to the scoreboard |
| `counter_scoreboard` | scoreboard | Predicts the next count from the previous observed inputs; compares, counts pass/fail |
| `counter_environment` | env + run_phase | Instantiates sequence / driver / monitor; enables them after reset; shuts them down at `sequence_done`; calls `final_report()` |
| `top_tb` | top module | Clock/reset generation, DUT + env + pool + scoreboard instantiation, end-of-test drain and `$finish` |

---

## Transaction Lifecycle

```
env          sequence          driver           DUT            monitor        scoreboard
 │               │                │               │               │               │
 │ start_seq=1   │                │               │               │               │
 ├──────────────▶│                │               │               │               │
 │               │ start_driving=1│               │               │               │
 │               ├───────────────▶│               │               │               │
 │               │                │ get_transaction()             │               │
 │               │                ├──────────────▶│               │               │
 │               │                │ en/mode       │               │               │
 │               │                ├──────────────▶│ count updates │               │
 │               │                │ driving_done=1│               │               │
 │               │◀───────────────┤               │               │               │
 │               │ next iteration │               │               │               │
 │               │ ... 15 times ...                │               │               │
 │               │ sequence_done=1                │               │               │
 │◀──────────────┤                │               │               │               │
 │ mon_enable=0  │                │               │               │               │
 │ wait 10 clk   │                │               │               │               │
 │ final_report()────────────────────────────────────────────────────────────────▶│
```

### Handshake Signals

| Signal | Producer | Consumer | Behavior |
|--------|----------|----------|----------|
| `start_sequence` | env | sequence | Level held high during the test |
| `start_driving` | sequence | driver | 1-cycle request per transaction |
| `driving_done` | driver | sequence | 1-cycle acknowledge after driving |
| `sequence_done` | sequence | env, top_tb | Level raised after 15 transactions |
| `monitoring_enable` | env | monitor | Gates scoreboard sampling |

---

## Scoreboard Prediction

The monitor presents the **previous** inputs together with the count they produced. The scoreboard therefore predicts from `last_en` / `last_mode` / `last_count`:

```
expected = last_en ? (last_mode ? wrap_inc(last_count) : wrap_dec(last_count))
                   : last_count;

if (obs_en) compare(expected, obs_count);   // only while DUT is enabled
last_en/last_mode/last_count = observed inputs;
```

This makes the checker independent of absolute time: any fixed observation latency cancels out as long as the stream is ordered.

---

## Reset and Shutdown

- `rst_n` asserted: DUT count → 0, monitor pipeline → 0, driver outputs → 0, sequence waits for `rst_n`.
- After reset: env waits 2 clocks, then enables monitor and sequence.
- At `sequence_done`: env disables monitor and sequence, drains 10 clocks, then prints the final report.
- `top_tb` also waits `env.seq_done`, drains 10 clocks, and calls `$finish`.

---

## v2.0 Class-Based Architecture (Planned)

```
uvmtb/
├── transaction/counter_transaction.sv   # extends uvm_sequence_item, rand en/mode
├── driver/counter_driver.sv             # uvm_driver #(counter_transaction)
├── monitor/counter_monitor.sv           # uvm_monitor, analysis_port
├── sequencer/counter_sequencer.sv       # uvm_sequencer #(counter_transaction)
├── sequence/counter_sequence.sv         # uvm_sequence body()
├── agent/counter_agent.sv               # sequencer + driver + monitor
├── scoreboard/counter_scoreboard.sv     # uvm_subscriber / analysis export
├── coverage/counter_coverage.sv         # covergroup: en × mode × count bins
├── env/counter_env.sv                   # agent + scoreboard + coverage
└── test/counter_test.sv                 # uvm_test, factory override
```

Migration tasks and trade-offs are tracked in `docs/design_decisions.md` (DD-CUVM-008) and the README roadmap.

---

## Related Documents

- `waveform_analysis.md` — timing diagrams and observation-latency analysis
- `design_decisions.md` — 8 decisions with alternatives and trade-offs
- `debug_log.md` — 6 debug cycles
- `../CHANGELOG.md` — version history
- `../WORKLOG.md` — daily trace
