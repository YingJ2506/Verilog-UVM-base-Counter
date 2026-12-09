# Debug Log - Counter UVM

## Debug Index

| ID | Date | Version | Component | Symptom | Root Cause | Fix |
|----|------|---------|-----------|---------|------------|-----|
| DBG-CUVM-001 | 2025-08 | v1.0 | monitor / scoreboard | `fail_count` grows from first comparison | Inputs observed before count reacted | `en_dly` / `mode_dly` / `count_out_dly` pipeline |
| DBG-CUVM-002 | 2025-08 | v1.0 | driver | Same transaction driven twice; duplicate log lines | `driving_done` stayed high | Clear `driving_done` in else branch |
| DBG-CUVM-003 | 2025-08 | v1.0 | env / tb | Simulation continued after sequence finished | Monitor/sequence never disabled | Env lowers enables at `sequence_done` |
| DBG-CUVM-004 | 2025-08 | v1.0 | transaction / driver | Redundant arrays and 16-bit temps for 1-bit signals | Legacy declarations | Remove unused array, use `logic` |
| DBG-CUVM-005 | 2025-08 | v0.9 | class-based TB | Class/interface environment failed to elaborate | Icarus limitation | Module-based fallback |
| DBG-CUVM-006 | 2025-08 | v0.9 | class-based TB | Undeclared `mono`, class handles used as instances | Draft code, no scoreboard | Archived as draft; not shipped |

---

## DBG-CUVM-001: Scoreboard Fails on the First Comparison

**Date**: 2025-08-27
**Version**: v1.0 (pre-fix)
**Component**: `counter_monitor` / `counter_scoreboard`

### Symptom

- `fail_count` increments from the first enabled cycle.
- Expected and actual values differ by exactly one count step.
- Failure pattern is consistent, not random.

### Hypotheses

1. DUT up/down direction inverted.
2. Scoreboard predicts with the current inputs instead of the previous ones.
3. Monitor observes `en`/`mode` one cycle earlier than `count_out`.

### Verification

- Dumped `en`, `mode`, `count_out`, `en_dly`, `mode_dly`, `count_out_dly`.
- At the failing edge, `count_out` matched the *previous* transaction's expectation.
- Removing the delay registers made the mismatch obvious: the monitor forwarded the new inputs with the old count.

### Root Cause

The monitor sampled `en`/`mode` and `count_out` at the same edge, but the DUT's count for those inputs appears one cycle later. The tuple handed to the scoreboard was internally inconsistent.

### Fix

```systemverilog
always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        en_dly <= 0; mode_dly <= 0; count_out_dly <= 0;
    end else begin
        en_dly <= en; mode_dly <= mode; count_out_dly <= count_out;
    end
end
```

Forward `en_dly` / `mode_dly` / `count_out_dly` to the scoreboard.

### Verification After Fix

- `fail_count = 0` across 15 transactions.
- Up, down, hold, and wrap cases all pass.

### Lesson

A monitor must emit a **consistent tuple**: the inputs and the output they caused. A fixed pipeline delay is harmless if both sides of the comparison see the same stream.

---

## DBG-CUVM-002: Driver Drives the Same Transaction Twice

**Date**: 2025-08-27
**Version**: v1.0
**Component**: `counter_driver`

### Symptom

- Driver log shows duplicate `trans_id` values.
- More transactions observed than the sequence issued.
- `driving_done` stayed high across multiple cycles.

### Hypotheses

1. `start_driving` held high by the sequence.
2. `driving_done` never cleared.
3. Driver task re-entered before the handshake completed.

### Verification

- Waveform: `start_driving` was a 1-cycle pulse, but `driving_done` remained high.
- Code: the `else` branch did not reset `driving_done` in an early revision.

### Root Cause

Without an explicit clear, `driving_done` remained asserted, so the driver's guard `start_driving && !driving_done` blocked new fetches while the sequence still saw a stale acknowledge.

### Fix

```systemverilog
end else begin
    driving_done <= 0;
end
```

### Verification After Fix

- Exactly one `[DRIVER]` line per sequence iteration.
- 15 unique `trans_id` values.

### Lesson

Every handshake pulse needs a default deassert path; do not rely on the consumer to clear it.

---

## DBG-CUVM-003: Test Does Not Shut Down Cleanly

**Date**: 2025-08-28
**Version**: v1.0
**Component**: `counter_environment` / `top_tb`

### Symptom

- After the 15th transaction, monitor and driver kept toggling.
- Simulation ran longer than necessary.
- Log had trailing monitor lines unrelated to the test.

### Hypotheses

1. `sequence_done` never asserted.
2. Environment did not disable components.
3. `$finish` missing or delayed.

### Verification

- Waveform: `sequence_done` rose correctly.
- `mon_enable` and `start_seq` stayed high afterward.
- Env initial block only waited for `seq_done` but did not clear the enables.

### Root Cause

No shutdown phase: the environment started components but never stopped them.

### Fix

```systemverilog
wait (seq_done);
mon_enable_ctrl = 0;
start_seq_ctrl  = 0;
repeat (10) @(posedge clk);
top_tb.scoreboard.final_report();
```

### Verification After Fix

- All activity stops at `sequence_done` + 1 cycle.
- Final report appears once, followed by `---End TEST---`.

### Lesson

A testbench needs an explicit shutdown phase, not just a start phase. Mirror UVM's `run_phase` / `report_phase` split even in module-based code.

---

## DBG-CUVM-004: Redundant Declarations and Width Mismatch

**Date**: 2025-09-07
**Version**: v1.0 cleanup
**Component**: `counter_transaction` / `counter_driver`

### Symptom

- Unused `trans_id` array.
- `en` / `mode` declared as 16-bit temporaries although the ports are 1 bit.
- Code review flags avoidable width conversions.

### Root Cause

Leftover declarations from an earlier revision that stored IDs in two parallel arrays and widened 1-bit signals.

### Fix

```systemverilog
// removed: logic trans_id [0:255];
// task outputs narrowed to 1 bit
task automatic get_transaction(output integer trans_id, output logic en, output logic mode);
...
// driver temporaries narrowed
logic local_en, local_mode;
```

### Verification After Fix

- Identical simulation result (`fail_count = 0`).
- Cleaner logs; no width-truncation warnings.

### Lesson

Keep declaration width equal to the signal's real width. Remove dead arrays instead of leaving them for "future use".

---

## DBG-CUVM-005: Class-Based Environment Fails to Elaborate

**Date**: 2025-08-26
**Version**: v0.9
**Component**: `counter_uvm_tb` / class-based components

### Symptom

- Compilation/elaboration errors around `class`, `virtual interface`, and class-handle usage.
- Environment could not run on EDA Playground (Icarus Verilog).

### Hypotheses

1. Syntax errors in the draft.
2. Missing UVM library.
3. Simulator does not support the required class features.

### Verification

- Minimal class + virtual interface test also failed.
- Icarus documentation confirms limited class/virtual-interface support.

### Root Cause

Tool limitation, compounded by draft-code errors.

### Decision

Ship v1.0 as a module-based UVM mapping. Keep class-based code as a private draft and make it the v2.0 target (`uvmtb/`).

### Lesson

Match the verification architecture to the available tool. A module-based mapping still demonstrates driver/monitor/scoreboard/sequence separation.

---

## DBG-CUVM-006: Legacy Class-Based TB Typos

**Date**: 2025-08-26
**Version**: v0.9 draft
**Component**: `counter_uvm_tb.sv`

### Symptom

- `mono = new(interf);` — undeclared identifier.
- `counter_driver dri;` declares a module instance, not a class handle.
- No scoreboard connection in the class-based top.

### Root Cause

Draft was abandoned mid-refactor when the tool limitation was confirmed.

### Resolution

Archived under `local_ref/legacy/class_based_draft/`; not part of the shipped v1.0. The v2.0 migration will rewrite these from scratch against a class-capable simulator.

### Lesson

Do not ship half-migrated code. Archive it with a clear status, and keep the public repo runnable.

---

## Debug Methodology

| Step | Action | Tool |
|------|--------|------|
| 1. Reproduce | Minimal test, capture waveform | EDA Playground + EPWave |
| 2. Hypothesize | List 3–5 causes, rank by likelihood | Code review |
| 3. Verify | `$display`, waveform zoom, compare tuples | EPWave |
| 4. Root cause | Isolate to a signal/edge | Waveform + log correlation |
| 5. Fix | Minimal change, keep handshake intact | Refactor |
| 6. Regress | Re-run 15 transactions, check `fail_count=0` | EDA Playground |
| 7. Document | Record here and link to decision | This log |

---

## Related Documents

- `design_decisions.md` — DD-CUVM-004/005/006 derived from these bugs
- `waveform_analysis.md` — timing evidence
- `architecture.md` — component context
- `../CHANGELOG.md` — version history
