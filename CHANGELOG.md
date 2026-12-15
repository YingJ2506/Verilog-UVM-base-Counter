# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Completed (v1.1 - Module-based Enhancement)
- C-10: WIDTH parameter propagation to monitor/scoreboard (support 4/8/16 bit). All `[7:0]` → `[WIDTH-1:0]`, `255` → `MAX_COUNT = (2**WIDTH) - 1`.
- C-11: Directed tests + boundary tests. Added `test_mode` input to `counter_transaction`; directed sequence: up×3, down×3, hold×2, up×2, down×2, up×1, down×1, hold×1. Set `test_mode=1` in `counter_tb` to enable.
- C-12: SVA protocol checker. New `tb/counter_sva.sv` with 7 assertions bound to `counter_dut` via `bind`:
  - A1: Reset value (count_out=0 after rst_n=0)
  - A2: Hold (en=0 → count_out unchanged)
  - A3: Up count (en=1,mode=1 → count_out+1, no wrap)
  - A4: Down count (en=1,mode=0 → count_out-1, no wrap)
  - A5: Wrap up (MAX_COUNT → 0)
  - A6: Wrap down (0 → MAX_COUNT)
  - A7: Range (count_out ≤ MAX_COUNT)

### Planned (v1.1 continued)
- (None — C-10 ~ C-12 all completed)

### Planned (v1.2 - Module-based Advanced)
- C-13: Multi-seed regression, CI-friendly scripts, functional coverage (if Icarus supports covergroup).

### Planned (v2.0 - Class-based UVM Migration)
- C-01 ~ C-09: class-based UVM migration (`uvmtb/`), TLM, functional coverage, multi-seed regression.
- **Branch Strategy**: v2.0 developed on separate branch `v2.0-class-based` (or new repo), **not on `main`**.
- **Simulator Requirement**: VCS / Questa (class-capable); EDA Playground (Icarus) cannot run class-based UVM.

## [1.0.0] - 2025-09-07

### Added
- `rtl/counter_dut.sv`: 8-bit up/down counter with asynchronous active-low reset, wrap at 0/255.
- Module-based UVM mapping:
  - `tb/counter_transaction.sv`: randomized transaction pool (`$urandom`), monotonic transaction IDs.
  - `tb/counter_sequence.sv`: 15-transaction flow with `start_driving` / `driving_done` handshake.
  - `tb/counter_driver.sv`: fetches transactions and drives DUT inputs.
  - `tb/counter_monitor.sv`: 1-stage delay pipeline (`en_dly`, `mode_dly`, `count_out_dly`) for cycle-accurate tuples.
  - `tb/counter_scoreboard.sv`: reference model with wrap-aware prediction, pass/fail counters, final report.
  - `tb/counter_environment.sv`: component wiring plus run/shutdown phase control.
  - `tb/counter_tb.sv`: top-level clock/reset, DUT, environment, pool, scoreboard.
- `docs/architecture.md`: block diagram, component responsibilities, transaction lifecycle, v2.0 layer plan.
- `docs/waveform_analysis.md`: up/down/hold/wrap/handshake/alignment/shutdown timing diagrams.
- `docs/design_decisions.md`: 8 decisions (DD-CUVM-001 ~ 008).
- `docs/debug_log.md`: 6 debug records (DBG-CUVM-001 ~ 006).
- `uvmtb/README.md`: planned class-based UVM directory layout.
- `sim/scripts/eda_playground_template.txt`: copy-paste setup for EDA Playground.

### Fixed
- Scoreboard off-by-one caused by monitor sampling inputs before the count reacted; fixed with delay pipeline.
- Driver re-driving the same transaction; fixed by clearing `driving_done` in the idle branch.
- Simulation continuing after the sequence finished; fixed by disabling monitor/sequence at `sequence_done`.
- Redundant `trans_id` array and 16-bit temporaries for 1-bit `en`/`mode`; narrowed declarations.

### Known Limitations
- Icarus Verilog cannot elaborate the class-based UVM environment; v1.0 uses a module-based mapping.
- `counter_monitor` is hard-coded to 8-bit `count_out`; parameterization is planned for v1.1 (C-10).
- No functional coverage yet; `covergroup` is planned for v1.2 (C-13) or v2.0 (C-06) depending on Icarus support.

## [0.9.0] - 2025-08-26

### Attempted
- Class-based testbench with `interface`, `virtual interface`, `class`, `randomize()`.
- Abandoned due to Icarus Verilog limitations and draft-code errors; archived under `local_ref/legacy/class_based_draft/`.

---

## Version History Summary

| Version | Milestone | Key Change |
|---------|-----------|------------|
| v0.9 | Class-based draft | interface + class environment (not runnable on Icarus) |
| v1.0 | Module-based UVM | transaction/sequence/driver/monitor/scoreboard/env, 15 random transactions, `fail_count=0` |
| v1.1 (target) | Module-based Enhancement | WIDTH parameterization, directed tests, SVA assertions |
| v1.2 (target) | Module-based Advanced | Multi-seed regression, coverage, CI scripts |
| v2.0 (target) | Class-based UVM | `uvm_*` components, TLM, coverage, regression (on separate branch) |
