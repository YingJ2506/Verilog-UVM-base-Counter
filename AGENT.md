# AGENT.md - Counter UVM 專案特有規則（私有，進 Git）

> 本檔僅適用於 `verilog/Counter_uvm_1` 獨立 Git Repo。跨專案通用規則請見 workspace root `AGENT.md`。
> 新 Session 進入本目錄時，優先參考本檔。

---

## 📋 專案現狀

| 項目 | 內容 |
|------|------|
| **專案名** | Counter UVM — 模組化類 UVM 計數器驗證平台 |
| **里程碑** | `v1.0-counter-uvm-module` 已完成並 Tag；`v1.1` C-10 WIDTH 參數化已完成 → `v1.1` C-11/C-12 進行中 → `v1.2` 進階驗證 → `v2.0-counter-uvm-class` |
| **RTL 檔案** | `rtl/counter_dut.sv`（模組 `counter_dut`，參數化 `WIDTH=8`） |
| **TB 檔案** | `tb/counter_transaction.sv`（交易池/Factory）<br>`tb/counter_sequence.sv`（測試流程/握手）<br>`tb/counter_driver.sv`（驅動 DUT）<br>`tb/counter_monitor.sv`（觀察/延遲對齊）<br>`tb/counter_scoreboard.sv`（參考模型/比對）<br>`tb/counter_environment.sv`（元件整合/階段控制）<br>`tb/counter_tb.sv`（Top TB：clock/reset、DUT、env、pool、scoreboard） |
| **EDA Playground** | `https://www.edaplayground.com/`（貼上 `rtl/` + `tb/` 7 個檔案，Compile options: `-g2012`，勾選 EPWave） |
| **GitHub Repo** | `https://github.com/YingJ2506/Verilog-UVM-base-Counter` |
| **Tag** | `v1.0-counter-uvm-module`（基線，已推送）→ `v1.1`、`v1.2`（Module-based 強化）→ `v2.0-counter-uvm-class`（Class-based 目標） |
| **VCD 輸出** | `counter_tb.vcd`（`tb/counter_tb.sv` 內 `$dumpfile`） |

---

## 🛠 驗證環境與限制（本專案適用）

| 工具 | 狀態 | 說明 |
|------|------|------|
| **EDA Playground** (Icarus + EPWave) | ✅ **主要驗證平台** | 貼上 `rtl/counter_dut.sv` + `tb/` 7 個 `.sv`，預設編譯參數即可；參見 `sim/scripts/eda_playground_template.txt` |
| **Verilator 5.044** (本地) | ⬜ 可用於編譯、模擬、產生 VCD、line/toggle 覆蓋率；不支援 `covergroup` | 尚未正式跑過 Counter UVM |
| **Yosys 0.37** | ❌ 不直接支援 `.sv` | 預設 Verilog-2005 前端，SystemVerilog 語法會 syntax error；合成非必要條件，可先不做 |
| **VCS / Questa** | ❌ 無授權 | **Class-based UVM (v2.0) 必需**；Functional Coverage (`covergroup`) 需商業工具 |

---

## ✅ 已驗證證據（v1.0 結案門檻）

| 項目 | 結果 | 如何查看 |
|------|------|----------|
| RTL 編譯 | ✅ `iverilog -Wall -g2012` 零 error | WSL Ubuntu + Icarus 12.0 / EDA Playground 實跑 |
| 15 筆隨機交易 | ✅ `=== TEST PASSED === PASS COUNT: 15` | `tb/counter_tb.sv` |
| 握手協議 | ✅ 每筆交易一次 `start_driving` / `driving_done` | EPWave 觀察手訊號 |
| Monitor 時序對齊 | ✅ 延遲管線修正後 `fail_count=0` | `docs/waveform_analysis.md` |
| 收尾機制 | ✅ `sequence_done` 後 monitor/sequence 關閉，乾淨結束 | `tb/counter_environment.sv` |
| VCD 波型 | ✅ 已產生 `counter_tb.vcd` | EPWave/GTKWave 開啟 |
| Git Tag | ✅ `v1.0-counter-uvm-module` 已推送 | GitHub Repo |

> 驗證環境：**Icarus Verilog 12.0**（與 EDA Playground 同版本）。測試實跑耗時 < 2 秒，模擬時間約 0.88 ms。

---

## ⚠️ TB 進階測試（已規劃於 v1.1/v1.2，**不阻擋 v1.0 結案**）

以下測試保留於路線圖，**優先推進 v1.1 參數化/SVA**，不強制立即啟用：
- 導向測試向量（環繞、背靠背、reset 中斷、特定序列）
- 多 seed 隨機測試
- 功能覆蓋率（`covergroup`：`en × mode × count`、環繞 bin、cross）——**視 Icarus 支援度決定 v1.1 或 v1.2 引入**
- SVA 協定檢查器（`bind` 模組：enable/模式/環繞/線保持）

如需壓力驗證，可在後續 Session 解開註解，搭配 Scoreboard 自動判斷。

---

## 📁 檔案命名規則（本專案）

- RTL：`rtl/counter_dut.sv`
- TB：`tb/counter_transaction.sv`、`tb/counter_sequence.sv`、`tb/counter_driver.sv`、`tb/counter_monitor.sv`、`tb/counter_scoreboard.sv`、`tb/counter_environment.sv`、`tb/counter_tb.sv`
- VCD 輸出：`counter_tb.vcd`（`tb/counter_tb.sv` 內 `$dumpfile`）
- EDA Playground 腳本：`sim/scripts/eda_playground_template.txt`
- 波型截圖：`sim/waveforms/counter_reset.png`、`counter_up.png`、`counter_down.png`、`counter_hold.png`、`counter_wrap_up.png`、`counter_wrap_down.png`、`counter_handshake.png`、`counter_monitor_align.png`、`counter_end.png`

---

## 🔄 Session 結束收尾（本專案）

1. 確認 RTL 編譯無錯誤 + Directed Test 功能正確 + SVA 斷言 PASS（若已實作）
2. 更新 `WORKLOG.md`（思考、除錯、決策、Warning 處理決策）
3. 更新 `CHANGELOG.md`（版本級變更，符合 Keep a Changelog）
4. 同步 `README.md`（呈現已完成工作，不寫待辦清單語氣）
5. 波型截圖存入 `sim/waveforms/`
6. Commit（Conventional Commits，例如 `feat(counter): ...`）
7. Push 到 `origin/main` + 打 Tag（里程碑達成後）

---

## 🎯 下一步計畫（本專案）

| Task | 版本 | 聚焦 | 技術挑戰 |
|------|------|------|----------|
| **C-10** | **v1.1** | **WIDTH 參數化傳遞** ✅ Done | Monitor/Scoreboard 吃參數、支援 4/8/16 bit、環繞邏輯參數化 |
| **C-11** | **v1.1** | **導向測試 + 邊界測試** ✅ Done (code) | 環繞、背靠背、模式切換、保持；test_mode=1 啟用導向序列 |
| **C-12** | **v2.0** | **SVA 協定檢查器** ⏳ Moved to v2.0 | Icarus 不支援 SVA，需 VCS/Questa；`bind counter_dut` 斷言遷至 class-based 版本 |
| **C-13** | **v1.2** | **進階驗證/覆蓋率/回歸** | 多 seed、CI 友善腳本、功能覆蓋率（視 Icarus 支援度） |
| **C-01** | **v2.0** | Transaction Class | `uvm_sequence_item`、`rand en/mode`、`convert2string` |
| **C-02** | **v2.0** | Interface + Driver | `virtual interface`、`uvm_driver`、`seq_item_port` |
| **C-03** | **v2.0** | Monitor + Scoreboard | `uvm_monitor`、`analysis_port`、`uvm_subscriber` 參考模型 |
| **C-04** | **v2.0** | Sequencer + Sequence | `uvm_sequencer`、`body()`、virtual sequence |
| **C-05** | **v2.0** | Agent + Environment | agent 封裝、active/passive 模式、env 組裝 |
| **C-06** | **v2.0** | Functional Coverage | `covergroup`：`en × mode × count`、環繞 bin、cross |
| **C-07** | **v2.0** | Tests + Regression | `uvm_test`、factory override、多 seed 回歸腳本 |
| **C-08** | **v2.0** | TLM 全面替換 | 移除全域變數與階層引用，改用 port/export |
| **C-09** | **v2.0** | v2.0 釋出 | `git tag v2.0-counter-uvm-class`、README/波型/報告完成 |

---

## 🌿 分支與版本策略（重要）

| 分支 | 用途 | 版本範圍 | 模擬器 |
|------|------|----------|--------|
| **`main`** | **Module-based UVM 穩定線** | `v1.0` → `v1.1` → `v1.2` → ... | Icarus (EDA Playground) |
| **`v2.0-class-based`** (或新 Repo) | **Class-based UVM 遷移線** | `v2.0-counter-uvm-class` | **VCS / Questa (必需)** |

> **原則**：
> - `main` **永遠保持「EDA Playground 貼上即跑」**。不引入 `class`、`virtual interface`、`uvm_pkg`。
> - v2.0 另開分支或新 Repo，**不動 `main`**。
> - `uvmtb/` 目錄在 `main` 上僅放規劃文檔；在 `v2.0-class-based` 上變成真正原始碼。

---

> 本檔為 Counter UVM 專案特有規則，跨專案通用工作流請見 workspace root `AGENT.md`。