# uvmtb - Class-Based UVM (v2.0 Target)

v1.0 在 Icarus Verilog 上以 module-based 形式映射 UVM 概念，可執行版本位於 `tb/`。
本目錄保留 v2.0 class-based 遷移的分層規劃；實際程式碼需 class-capable 模擬器（VCS/Questa）。

## Planned Layout

```
uvmtb/
├── transaction/
│   └── counter_transaction.sv   # extends uvm_sequence_item; rand bit en, mode
├── driver/
│   └── counter_driver.sv        # uvm_driver #(counter_transaction); seq_item_port
├── monitor/
│   └── counter_monitor.sv       # uvm_monitor; analysis_port #(counter_transaction)
├── sequencer/
│   └── counter_sequencer.sv     # uvm_sequencer #(counter_transaction)
├── sequence/
│   └── counter_sequence.sv      # uvm_sequence #(counter_transaction); body()
├── agent/
│   └── counter_agent.sv         # sequencer + driver + monitor; active/passive
├── scoreboard/
│   └── counter_scoreboard.sv    # uvm_subscriber; reference model + comparator
├── coverage/
│   └── counter_coverage.sv      # covergroup: en × mode × count, wrap bins
├── env/
│   └── counter_env.sv           # agent + scoreboard + coverage
└── test/
    └── counter_test.sv          # uvm_test; factory override; raise/drop objection
```

## Module-Based → Class-Based Mapping

| v1.0 (`tb/`) | v2.0 (`uvmtb/`) |
|--------------|-----------------|
| `counter_transaction` (pool) | `uvm_sequence_item` + factory |
| `counter_sequence` + handshake | `uvm_sequence::body()` + `uvm_sequencer` |
| `counter_driver` + `start_driving` | `uvm_driver` + `seq_item_port.get_next_item()` |
| `counter_monitor` + hierarchical call | `uvm_monitor` + `analysis_port.write()` |
| `counter_scoreboard` + direct call | `uvm_subscriber` + `analysis_export` |
| `counter_environment` + `initial` phases | `uvm_env` + `build/connect/run` phases |
| `top_tb` | `uvm_test` + `run_test()` |

## Status

| Item | Status |
|------|--------|
| v1.0 module-based platform | ✅ runs on Icarus, `fail_count=0` |
| v2.0 class-based components | 📋 planned (C-01 ~ C-09) |
| Functional coverage | 📋 planned (C-06) |
| Multi-seed regression | 📋 planned (C-07) |

See `../docs/architecture.md` and `../docs/design_decisions.md` (DD-CUVM-008) for details.
