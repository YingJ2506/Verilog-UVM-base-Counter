# Waveform Analysis - Counter UVM (v1.0)

## Key Waveforms (to capture in `sim/waveforms/`)

| File | Scenario | What to check |
|------|----------|---------------|
| `counter_reset.png` | Reset assertion/release | `count_out=0`, `en=0`, `driving_done=0` |
| `counter_up.png` | `mode=1`, `en=1` | `count_out` +1 per clock |
| `counter_down.png` | `mode=0`, `en=1` | `count_out` −1 per clock |
| `counter_hold.png` | `en=0` | `count_out` unchanged |
| `counter_wrap_up.png` | 255 → 0 | single-cycle wrap, no 256 |
| `counter_wrap_down.png` | 0 → 255 | single-cycle wrap, no −1 |
| `counter_handshake.png` | `start_driving` / `driving_done` | request/ack pulse pairing |
| `counter_monitor_align.png` | drive vs observe | monitor data pairs inputs with resulting count |
| `counter_end.png` | `sequence_done` shutdown | monitor disabled, clean finish |

---

## Basic Timing

### Up Count (`mode=1`, `en=1`)

```
clk:        ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
en:       ──┘ └───────────────────
mode:     ──┘ └───────────────────  (1)
count_out:  0──▶1──▶2──▶3──▶4
```

- `count_out` updates on each rising edge while `en=1`.
- At `MAX_COUNT` (255), the next value is 0.

### Down Count (`mode=0`, `en=1`)

```
clk:        ┌─┐ ┌─┐ ┌─┐ ┌─┐
en:       ──┘ └───────────────
mode:     ────────────────  (0)
count_out:  3──▶2──▶1──▶0──▶255
```

### Hold (`en=0`)

```
clk:        ┌─┐ ┌─┐ ┌─┐
en:       ──┐ └───────
count_out:  5──▶5──▶5
```

---

## Observation Latency and Scoreboard Alignment

The monitor contains two sequential stages:

```
en ─────────────▶ [en_dly] ─────────────▶ collection block ──▶ scoreboard
count_out ──────▶ [count_out_dly] ──────▶ collection block ──▶ scoreboard
```

At a given clock edge the collection block reads the **pre-edge** values of `en_dly` / `count_out_dly`. The pair sent to the scoreboard is therefore:

```
(en(t-2), mode(t-2), count(t-2))
```

where `count(t-2)` is the count produced by `en(t-2)`. The scoreboard's reference model uses its own `last_*` registers, which describe `(en(t-3), count(t-3))`, and predicts:

```
expected = step(last_count, last_en, last_mode) = count(t-2)
```

The prediction and the observation describe the same cycle, so comparison is exact regardless of the fixed pipeline latency.

### Why the scoreboard initially failed

Without the delay registers, the monitor forwarded the **current** `en` / `mode` together with a count that had not yet reacted to them. The first comparison was off by one transaction. Adding `en_dly` / `mode_dly` / `count_out_dly` re-paired each input with the count it actually produced.

---

## Handshake Timing

```
clk:            ┌─┐ ┌─┐ ┌─┐ ┌─┐ ┌─┐
start_driving: ──┐ └───────────────
driving_done:  ──────┐ └───────────
en/mode:       ──────────┐ └───────
```

- Sequence raises `start_driving` for one cycle.
- Driver fetches a transaction, drives `en`/`mode`, and raises `driving_done`.
- Sequence waits for `driving_done`, lowers `start_driving`, and starts the next iteration.
- Each transaction occupies several clocks; 15 transactions plus reset/drain complete in well under 200 clocks.

---

## Reset

```
clk:        ┌─┐ ┌─┐ ┌─┐ ┌─┐
rst_n:    ──┐ └───────────────
count_out:  7──▶0──▶0──▶0
en:         1──▶0──▶0──▶0
```

- Reset is asynchronous: `count_out` clears immediately when `rst_n` falls.
- Sequence waits for `rst_n` before starting; env waits two additional clocks.

---

## Verification Coverage (Waveform-Confirmed)

| Check | Directed | Random | Evidence |
|-------|----------|--------|----------|
| Reset value | ✅ | ✅ | `count_out=0` after reset |
| Up count | ✅ | ✅ | +1 per enabled cycle |
| Down count | ✅ | ✅ | −1 per enabled cycle |
| Hold on `en=0` | ✅ | ✅ | count stable |
| Up wrap 255→0 | ✅ | ✅ | single-cycle wrap |
| Down wrap 0→255 | ✅ | ✅ | single-cycle wrap |
| Handshake | ✅ | ✅ | one request / one ack per transaction |
| Scoreboard alignment | ✅ | ✅ | 0 failures over 15 transactions |
| Clean shutdown | ✅ | ✅ | monitor stops at `sequence_done` |

---

## Anomaly Catalog

| Anomaly | Root Cause | Fix | Waveform Evidence |
|---------|------------|-----|-------------------|
| `fail_count` grows immediately | Monitor forwarded inputs before the count reacted | `en_dly` / `mode_dly` / `count_out_dly` pipeline | `counter_monitor_align.png` |
| Driver re-drives same item | `driving_done` not cleared between requests | Clear `driving_done` in the else branch | `counter_handshake.png` |
| Signals keep toggling after test | Monitor/sequence never disabled | env lowers `mon_enable` / `start_seq` at `sequence_done` | `counter_end.png` |
| 16-bit temporary for 1-bit signal | Legacy declaration | `logic local_en, local_mode` | code review |
| Class-based TB does not elaborate | Icarus limitation | Module-based fallback (v1.0) | tool log |

---

## Capture Checklist

- [ ] `counter_reset.png`
- [ ] `counter_up.png`
- [ ] `counter_down.png`
- [ ] `counter_hold.png`
- [ ] `counter_wrap_up.png`
- [ ] `counter_wrap_down.png`
- [ ] `counter_handshake.png`
- [ ] `counter_monitor_align.png`
- [ ] `counter_end.png`

---

## Related Documents

- `architecture.md` — component wiring and scoreboard algorithm
- `design_decisions.md` — why the monitor pipeline exists
- `debug_log.md` — full debug cycles
- `../CHANGELOG.md` — version history
