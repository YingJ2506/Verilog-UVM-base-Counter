# Design Decisions - Counter UVM

## Decision Index

| ID | Topic | Status | Date |
|----|-------|--------|------|
| DD-CUVM-001 | Module-Based Fallback Instead of Class-Based UVM | ✅ Done | 2025-08 |
| DD-CUVM-002 | Transaction Pool as Factory Stand-In | ✅ Done | 2025-08 |
| DD-CUVM-003 | Explicit Handshake Instead of TLM Ports | ✅ Done | 2025-08 |
| DD-CUVM-004 | Monitor Delay Pipeline for Cycle Alignment | ✅ Done | 2025-08 |
| DD-CUVM-005 | Scoreboard Predicts From Previous Observation | ✅ Done | 2025-08 |
| DD-CUVM-006 | Environment Owns Phase Control | ✅ Done | 2025-08 |
| DD-CUVM-007 | Pool and Scoreboard Instantiated at Top Level | ✅ Done | 2025-09 |
| DD-CUVM-008 | v2.0 Class-Based + TLM Migration | 📋 Planned | C-01 |

---

## DD-CUVM-001: Module-Based Fallback Instead of Class-Based UVM

### Background

The first attempt used SystemVerilog `class`, `virtual interface`, `randomize()`, and a UVM-style testbench. Icarus Verilog on EDA Playground could not elaborate the class-based environment reliably.

### Options

| Option | Fidelity to UVM | Runs on Icarus | Schedule impact |
|--------|-----------------|----------------|-----------------|
| A: Keep class-based, wait for VCS/Questa | High | ❌ | Blocked |
| B: Module-based UVM mapping | Medium | ✅ | Ships v1.0 |
| C: Plain directed TB only | Low | ✅ | Loses architecture |

### Decision: **Option B**

Each UVM concept is mapped to a module:

| UVM | v1.0 module |
|-----|-------------|
| sequence item | `counter_transaction` |
| sequence + sequencer | `counter_sequence` |
| driver | `counter_driver` |
| monitor | `counter_monitor` |
| scoreboard | `counter_scoreboard` |
| env | `counter_environment` |

### Rationale

- Restores a runnable, demonstrable verification platform on the available tool.
- The layering, handshake, and checker logic are preserved, so the migration to classes later is mechanical.
- Documents the tool limitation honestly instead of hiding non-working code.

### Impact

- v1.0 ships and passes 15 randomized transactions.
- Class-based architecture remains the v2.0 target (`uvmtb/`).

---

## DD-CUVM-002: Transaction Pool as Factory Stand-In

### Background

UVM uses `uvm_sequence_item` objects created by a factory. Modules cannot dynamically allocate class objects.

### Decision

Use fixed arrays indexed by a monotonic transaction ID:

```systemverilog
logic trans_en   [0:255];
logic trans_mode [0:255];
integer current_trans_id;

task automatic create_random_transaction(output integer trans_id);
    trans_id = current_trans_id;
    trans_en[trans_id]   = $urandom % 2;
    trans_mode[trans_id] = $urandom % 2;
    current_trans_id++;
endtask
```

### Rationale

- `$urandom % 2` gives 50/50 `en` / `mode`, enough to exercise up/down/hold.
- Monotonic IDs give each transaction a stable identity for logging.
- No dynamic allocation, so it runs on Icarus.

### Impact

- 256-slot ceiling; 15 transactions used.
- IDs are never reused, which makes driver/monitor logs traceable.

---

## DD-CUVM-003: Explicit Handshake Instead of TLM Ports

### Background

TLM ports (`put` / `get` / `analysis_port`) require classes and the UVM library.

### Options

| Option | Decoupling | Tool support |
|--------|------------|--------------|
| A: Global variables only | Low | ✅ |
| B: `start` / `done` handshake | Medium | ✅ |
| C: TLM ports | High | ❌ on Icarus |

### Decision: **Option B**

```
sequence ──start_driving──▶ driver
sequence ◀──driving_done─── driver
sequence ──sequence_done──▶ env / top_tb
```

### Rationale

- One request produces exactly one transaction; no double-driving.
- Handshake is visible in EPWave, which makes debug straightforward.
- Only 1-bit control signals; no shared mutable state beyond the pool.

### Impact

- Each transaction takes several clocks, acceptable for 15 items.
- Migration to `uvm_sequencer` / `uvm_driver` preserves the same protocol semantics.

---

## DD-CUVM-004: Monitor Delay Pipeline for Cycle Alignment

### Background

The first scoreboard version failed immediately: the monitor paired the current `en` / `mode` with a `count_out` that had not yet reacted.

### Options

| Option | Alignment | Complexity |
|--------|-----------|------------|
| A: Compare current inputs to current count | Off by one | Low |
| B: Predict with `next_count` inside scoreboard | Fragile | Medium |
| C: Pipeline inputs in monitor | Exact | Low |

### Decision: **Option C**

```systemverilog
always_ff @(posedge clk) begin
    en_dly        <= en;
    mode_dly      <= mode;
    count_out_dly <= count_out;
end
```

The collection block forwards `en_dly` / `mode_dly` / `count_out_dly`, so each input is paired with the count it produced.

### Rationale

- Keeps the scoreboard a pure reference model with no knowledge of DUT latency.
- Any fixed pipeline delay cancels out because both prediction and observation use the same stream.
- Minimal code: three flops.

### Impact

- `fail_count = 0` over 15 transactions.
- Observation latency is a constant 2 cycles; irrelevant to pass/fail.

---

## DD-CUVM-005: Scoreboard Predicts From Previous Observation

### Background

The scoreboard must know the count *before* applying the current inputs. The monitor streams `(en, mode, count)` tuples.

### Decision

Keep `last_en` / `last_mode` / `last_count`; predict the count that the *next* observed tuple should contain:

```systemverilog
if (last_en) begin
    expected = last_mode ? wrap_inc(last_count) : wrap_dec(last_count);
end else begin
    expected = last_count;
end
if (obs_en) compare(expected, obs_count);
```

### Rationale

- Stateless with respect to absolute time; only the previous tuple matters.
- Wrap handling is explicit (255→0, 0→255).
- Checks only when `en=1`, because holding is not a count event.

### Impact

- `pass_count` counts enabled cycles; `fail_count` counts mismatches.
- `en=0` cycles update the reference state without inflating pass count.

---

## DD-CUVM-006: Environment Owns Phase Control

### Background

The initial test kept driver and monitor running after the sequence finished, wasting simulation time and producing trailing log noise.

### Decision

`counter_environment` runs a phase controller:

```systemverilog
wait (rst_n);
repeat (2) @(posedge clk);
mon_enable_ctrl = 1;
start_seq_ctrl  = 1;
wait (seq_done);
mon_enable_ctrl = 0;   // stop monitor
start_seq_ctrl  = 0;   // stop sequence
repeat (10) @(posedge clk);
top_tb.scoreboard.final_report();
```

### Rationale

- Mirrors UVM `run_phase` → `extract/check/report_phase`.
- Single owner for start/stop prevents components from drifting.
- Clean shutdown makes the waveform end at a well-defined point.

### Impact

- No activity after `sequence_done`.
- Final report is emitted exactly once.

---

## DD-CUVM-007: Pool and Scoreboard Instantiated at Top Level

### Background

The driver and monitor reach the pool and scoreboard through hierarchical references (`top_tb.trans_pool`, `top_tb.scoreboard`).

### Options

| Option | Encapsulation | Refactor cost |
|--------|---------------|---------------|
| A: Instantiate pool/scoreboard inside env | High | Medium |
| B: Instantiate at top, reference hierarchically | Low | Zero |

### Decision: **Option B for v1.0**

### Rationale

- Keeps the working v1.0 structure stable.
- Hierarchical references are acceptable in a small module-based TB.
- Encapsulation is explicitly listed as a v2.0 task.

### Impact / Debt

- `counter_driver` and `counter_monitor` are not reusable outside `top_tb`.
- DD-CUVM-008 moves both into `counter_env` with TLM connections.

---

## DD-CUVM-008: v2.0 Class-Based + TLM Migration (Planned)

### Target

```
uvmtb/
├── transaction/counter_transaction.sv   # uvm_sequence_item, rand en/mode
├── driver/counter_driver.sv             # uvm_driver, seq_item_port
├── monitor/counter_monitor.sv           # uvm_monitor, analysis_port
├── sequencer/counter_sequencer.sv       # uvm_sequencer
├── sequence/counter_sequence.sv         # body(): 15 items
├── agent/counter_agent.sv               # sequencer + driver + monitor
├── scoreboard/counter_scoreboard.sv     # analysis export + reference model
├── coverage/counter_coverage.sv         # covergroup
├── env/counter_env.sv                   # agent + scoreboard + coverage
└── test/counter_test.sv                 # uvm_test + factory override
```

### Planned Decisions

| Topic | Choice | Reason |
|-------|--------|--------|
| Communication | TLM `seq_item_port` / `analysis_port` | Remove globals and hierarchical refs |
| Sequence/sequencer | Split responsibilities | Standard UVM flow control |
| Checking | `uvm_subscriber` scoreboard | Observer pattern, reusable |
| Coverage | `covergroup` on `en × mode × count` | Functional closure |
| Regression | Multiple seeds + `uvm_report_server` | Reproducible pass/fail |

### Open Questions

- Which class-capable simulator is available for CI (VCS/Questa)?
- Whether to keep the module-based TB as a fast smoke test.
- Coverage closure targets (state bins, transition bins, cross bins).

---

## Related Documents

- `architecture.md` — component wiring, scoreboard algorithm
- `waveform_analysis.md` — timing evidence for DD-004/005
- `debug_log.md` — bugs that triggered these decisions
- `../CHANGELOG.md` — version history
