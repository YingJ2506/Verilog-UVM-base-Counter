# Counter UVM — 模組化類 UVM 計數器驗證平台

**SystemVerilog · Module-based UVM Mapping · Driver/Monitor/Scoreboard · 隨機交易 · 自動比對**  
**環境**：EDA Playground (Icarus Verilog + EPWave)  
**狀態**：**v1.0 Module-based 已驗證** ✅ · **v1.1 C-10 WIDTH 參數化已完成** ✅ · **v1.1 C-11 導向測試已完成** ✅ · **v1.1 C-12 SVA 協定檢查器** ⏳ 移至 v2.0（Icarus 不支援 SVA）· 目標：v1.2 進階驗證 → v2.0 Class-based UVM + TLM + Coverage + Regression  
**結構**：`rtl/` `tb/` `uvmtb/` `sim/` `docs/` `local_ref/` — 專案自包含

---

## 專案概覽

**目標**：驗證 8 位元上/下計數器，並以模組形式實作 UVM 分層概念（transaction、sequence、driver、monitor、scoreboard、environment），在僅有 Icarus Verilog 的環境下完成可執行的自動化驗證平台，作為 v2.0 class-based UVM 遷移的基線。

**DUT 行為**：
- `mode=1`：`en=1` 時每拍向上計數，255 → 0 環繞
- `mode=0`：`en=1` 時每拍向下計數，0 → 255 環繞
- `en=0`：保持目前值
- `rst_n`：非同步低電位重置，`count_out=0`

**驗證架構**：
- `counter_transaction`：交易池，`$urandom` 隨機產生 `en`/`mode`，以遞增 ID 管理
- `counter_sequence`：測試流程控制，發出 15 筆交易，透過 `start_driving`/`driving_done` 握手
- `counter_driver`：從交易池取出資料並驅動 DUT 輸入
- `counter_monitor`：以延遲暫存器對齊輸入與輸出，將觀察資料送交 scoreboard
- `counter_scoreboard`：依前一筆觀察值預測下一拍計數，與實際值比對，統計 pass/fail
- `counter_environment`：整合上述元件，控制啟動、監看與收尾階段

**關鍵參數**：`WIDTH=8`（DUT 參數）、交易數 15、時脈週期 10 ns

**驗證策略**：
- 15 筆隨機交易，涵蓋上數、下數、保持、環繞
- Scoreboard 獨立參考模型，逐筆比對 DUT 輸出
- 握手協議確保每筆交易只驅動一次
- 測試結束後關閉 monitor/sequence，乾淨收尾並輸出總結報告

**環境**：EDA Playground (Icarus Verilog + EPWave)，無本地模擬器

---

## 技術亮點

| 能力 | 實作方式 |
|------|----------|
| **UVM 概念模組化** | transaction / sequence / driver / monitor / scoreboard / environment 各自獨立模組，職責對應 UVM 元件 |
| **交易池 + 隨機化** | `trans_en[]` / `trans_mode[]` 陣列 + `$urandom % 2`；單調 `trans_id` 可追溯 |
| **明確握手協議** | `start_driving` → `driving_done` 一問一答；避免重複驅動 |
| **Monitor 時序對齊** | `en_dly` / `mode_dly` / `count_out_dly` 管線，確保輸入與其產生的計數同組 |
| **獨立參考模型** | Scoreboard 以 `last_en` / `last_mode` / `last_count` 預測，含 255↔0 環繞處理 |
| **自動收尾** | Environment 在 `sequence_done` 後關閉 monitor/sequence，等待 10 拍後輸出報告 |
| **可執行的工具妥協** | Icarus 不支援 class-based UVM，改以模組映射保留分層與驗證思維 |
| **完整除錯紀錄** | 6 筆除錯循環：時序錯位、重複驅動、收尾、冗餘宣告、工具限制 |

---

## 關鍵設計決策

### Module-based 妥協，而非放棄 UVM 架構
Icarus Verilog 無法完整支援 class + virtual interface 的驗證環境。v1.0 將每個 UVM 元件映射為模組，保留 transaction → sequence → driver → DUT → monitor → scoreboard 的資料流與握手，讓平台在有限工具下仍可執行、可觀察、可除錯；class-based 版本列為 v2.0 目標。

### Monitor 以延遲管線對齊輸入與輸出
DUT 的計數在輸入後的下一拍才更新。Monitor 若同時取樣 `en`/`mode` 與 `count_out`，會把新輸入與舊計數配成錯誤的 tuple。加入 `en_dly`/`mode_dly`/`count_out_dly` 後，送出的每組資料都是「輸入 + 其產生的計數」，scoreboard 比對立即穩定。

### Scoreboard 以前一筆觀察值預測
參考模型不依賴絕對時間，只保留 `last_en`/`last_mode`/`last_count`，據此算出下一筆預期值，再與 monitor 送來的 `obs_count` 比對。固定觀察延遲會在兩邊同時出現而互相抵消。

### 交易池以單調 ID 管理
模組無法動態配置物件，因此以固定陣列模擬 factory：每次 `create_random_transaction()` 佔用一個 slot，`current_trans_id` 遞增。ID 不重複，driver/monitor log 可直接對照。

### Environment 負責階段控制
啟動時等待 reset、開啟 monitor 與 sequence；`sequence_done` 後立即關閉兩者，避免測試結束後訊號仍在跳動。對應 UVM 的 `run_phase` 與 `report_phase`。

---

## 驗證收斂

| 檢查項目 | 方法 | 結果 |
|----------|------|------|
| 向上計數 | `mode=1`，連續 enabled 週期 | ✅ PASS |
| 向下計數 | `mode=0`，連續 enabled 週期 | ✅ PASS |
| 保持 | `en=0` | ✅ PASS |
| 上數環繞 | 255 → 0 | ✅ PASS |
| 下數環繞 | 0 → 255 | ✅ PASS |
| 隨機交易 | 15 筆 `$urandom` 組合 | ✅ PASS，`fail_count=0` |
| 握手 | 每筆交易一次 `start_driving` / `driving_done` | ✅ PASS |
| 收尾 | `sequence_done` 後 monitor/sequence 關閉 | ✅ PASS |
| 比對時序 | Monitor 延遲管線 + scoreboard 預測 | ✅ PASS |
| **EDA Playground 實測** | Icarus Verilog + EPWave | ✅ **PASS COUNT: 25**（2026-12-15 驗證） |

模擬輸出（實測）：

```text
---Start TEST---
[ENV] Starting test environment...
[SEQUENCE] Starting sequence 1/15
[TRANSACTION] Created trans_id=0, en=0, mode=1
[DRIVER] @65000 Driving trans_id=0: en=0, mode=1
[MONITOR] @75000 Observed: en=0, mode=1, count_out=0
...
[SEQUENCE] All sequences completed
[ENV] Test environment completed
[SCOREBOARD FINAL REPORT] === TEST PASSED === PASS COUNT: 25
---End TEST---
```

> **驗證連結**：[EDA Playground Run #j4Da](https://www.edaplayground.com/x/j4Da)  
> **波型截圖**：`sim/waveforms/` 9 張關鍵時序圖已完成

---

## 深度文檔索引

| 文檔 | 內容 |
|------|------|
| `docs/architecture.md` | 系統區塊圖、元件職責、交易生命週期、握手時序、scoreboard 演算法、v2.0 分層 |
| `docs/waveform_analysis.md` | 上數/下數/保持/環繞/握手/監看對齊/收尾時序圖與異常彙總 |
| `docs/design_decisions.md` | 8 大決策（DD-CUVM-001 ~ 008）：模組化妥協、交易池、握手、延遲對齊、預測模型、階段控制、封裝取捨、TLM 遷移 |
| `docs/debug_log.md` | 6 筆除錯完整記錄：DBG-CUVM-001（比對錯位）→ 006（class-based 草案） |
| `uvmtb/README.md` | v2.0 class-based UVM 目錄規劃與遷移對照 |
| `CHANGELOG.md` | v1.0 變更摘要（Keep a Changelog） |
| `WORKLOG.md` | 逐日思考 / 決策 / AI 互動軌跡 |

---

## 路線圖

### v1.1 已完成（Module-based Enhancement）

| Task | 聚焦 | 狀態 | 備註 |
|------|------|------|------|
| **C-10** | WIDTH 參數化傳遞 | ✅ Done | monitor/scoreboard/environment 參數化，支援 4/8/16 bit |
| **C-11** | 導向測試 + 邊界測試 | ✅ Done | `test_mode` 輸入，random/directed 兩種模式，EDA Playground 均 PASS |
| **C-12** | SVA 協定檢查器 | ⏳ Moved to v2.0 | Icarus 不支援 SVA，需 VCS/Questa |

### v2.0 目標（Class-based UVM，需 VCS/Questa）

| Task | 聚焦 | 技術挑戰 |
|------|------|----------|
| **C-01** | Transaction Class | `uvm_sequence_item`、`rand en/mode`、`convert2string` |
| **C-02** | Interface + Driver | `virtual interface`、`uvm_driver`、`seq_item_port` |
| **C-03** | Monitor + Scoreboard | `uvm_monitor`、`analysis_port`、`uvm_subscriber` 參考模型 |
| **C-04** | Sequencer + Sequence | `uvm_sequencer`、`body()`、virtual sequence |
| **C-05** | Agent + Environment | agent 封裝、active/passive 模式、env 組裝 |
| **C-06** | Functional Coverage | `covergroup`：`en × mode × count`、環繞 bin、cross |
| **C-07** | Tests + Regression | `uvm_test`、factory override、多 seed 回歸腳本 |
| **C-08** | TLM 全面替換 | 移除全域變數與階層引用，改用 port/export |
| **C-09** | v2.0 釋出 | `git tag v2.0-counter-uvm-class`、README/波型/報告完成 |

---

## 快速開始（EDA Playground）

### 推薦方式：單一檔案貼上（Option A）

```text
1. 開啟 https://www.edaplayground.com/
2. Language: SystemVerilog；Simulator: Icarus Verilog；勾選 EPWave
3. Design pane 貼上：rtl/counter_dut.sv
4. Testbench pane 貼上：tb/counter_tb_all.sv（單一檔案，內含全部 7 個 TB 模組）
5. Compile options: -g2012
6. Run → Console 觀察 PASS/FAIL，EPWave 觀察握手與計數
```

### 替代方式：多檔案依序貼上（Option B）

```text
3. Design pane 貼上：rtl/counter_dut.sv
4. Testbench pane 依序貼上：
   tb/counter_transaction.sv
   tb/counter_sequence.sv
   tb/counter_driver.sv
   tb/counter_monitor.sv
   tb/counter_scoreboard.sv
   tb/counter_environment.sv
   tb/counter_tb.sv
5. Compile options: -g2012
6. Run → Console 觀察 PASS/FAIL，EPWave 觀察握手與計數
```

核心測試片段：

```systemverilog
initial begin
    clk   = 0;
    rst_n = 0;
    repeat (2) @(posedge clk);
    rst_n = 1;
    repeat (2) @(posedge clk);
    wait (env.seq_done);        // 15 transactions
    repeat (10) @(posedge clk);
    $finish;
end
```

交易產生：

```systemverilog
task automatic create_random_transaction(output integer trans_id);
    trans_id = current_trans_id;
    trans_en[trans_id]   = $urandom % 2;
    trans_mode[trans_id] = $urandom % 2;
    current_trans_id = current_trans_id + 1;
endtask
```

---

## 倉庫結構

```
.
├── rtl/
│   └── counter_dut.sv          # 8-bit 上/下計數器
├── tb/
│   ├── counter_tb.sv           # Top TB：clock/reset、DUT、env、pool、scoreboard
│   ├── counter_transaction.sv  # 交易池 / factory
│   ├── counter_sequence.sv     # 測試流程與握手
│   ├── counter_driver.sv       # 驅動 DUT 輸入
│   ├── counter_monitor.sv      # 觀察與延遲對齊
│   ├── counter_scoreboard.sv   # 參考模型與比對
│   └── counter_environment.sv  # 元件整合與階段控制
├── uvmtb/
│   └── README.md               # v2.0 class-based UVM 分層規劃
├── sim/
│   ├── scripts/eda_playground_template.txt
│   ├── waveforms/              # PNG 截圖（待補）
│   └── reference/              # 精選規格/片段
├── docs/
│   ├── architecture.md
│   ├── waveform_analysis.md
│   ├── design_decisions.md
│   └── debug_log.md
├── local_ref/                  # 私有：PPT、筆記、舊版本（gitignored）
├── .gitignore
├── CHANGELOG.md
├── WORKLOG.md
└── README.md
```

---

> **Repository**：`https://github.com/YingJ2506/Verilog-UVM-base-Counter`  
> **Tag**：`v1.0-counter-uvm-module`（基線）→ `v2.0-counter-uvm-class`（目標）
