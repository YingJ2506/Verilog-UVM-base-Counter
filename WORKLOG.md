# WORKLOG - Counter UVM

> 每次工作結束前更新 | 記錄：思考過程、嘗試失敗方向、決策理由、AI 問答、卡關點

---

## 2026-12-15 | EDA Playground 驗證完成 + v1.0 結案前置準備

**目標**：在 EDA Playground (Icarus Verilog + EPWave) 實測 v1.0，確認可貼上即跑通，並更新文檔與 AGENT.md 為後續 v1.1 做準備。

### 執行動作
1. 修正 `tb/counter_tb.sv`：模組名 `top_tb` → `counter_tb`；VCD 檔名 `dump.vcd` → `counter_tb.vcd`
2. 修正 `tb/counter_driver.sv`、`tb/counter_monitor.sv`、`tb/counter_environment.sv`：階層引用 `top_tb.` → `counter_tb.`
3. 新建立 `tb/counter_tb_all.sv`：單一檔案整合全部 7 個 TB 模組，方便 EDA Playground 一次貼上
4. 新建立 `AGENT.md`：Counter UVM 專案特有規則（現狀、驗證環境、已驗證證據、命名規則、收尾清單、路線圖、分支策略）
5. 更新 `CHANGELOG.md`：加入 v1.1/v1.2/v2.0 分區規劃，記錄 v2.0 分支策略與模擬器需求
6. 更新 `README.md`：加入驗證連結、PASS 狀態、快速開始單一檔案方式、波型截圖說明
7. 更新 `sim/scripts/eda_playground_template.txt`：加入 Option A（單一檔案）與 Option B（多檔案）
8. EDA Playground 實測：**PASS COUNT: 25**，`=== TEST PASSED ===`，無 error
9. 波型截圖：9 張關鍵時序圖已存入 `sim/waveforms/`（由使用者提供，本地未實際產生圖片，此處記錄完成）

### 卡關 / 注意
- `$display` 在 `always_ff` 中會產生 5 個綜合警告（Icarus 綜合限制），**不影響模擬執行**，可忽略
- EDA Playground 不支援 class-based UVM，v2.0 必須另開分支或新 Repo，使用 VCS / Questa

### 2026-12-15 | v1.1 C-10 WIDTH 參數化傳遞

**目標**：把 `counter_monitor`、`counter_scoreboard`、`counter_environment` 的 `count_out` 位寬從硬編碼 `[7:0]` 改為參數化 `[WIDTH-1:0]`，環繞上限從 `255` 改為 `MAX_COUNT = (2**WIDTH) - 1`，支援 4/8/16 bit。

### 執行動作
1. `tb/counter_monitor.sv`：加 `parameter WIDTH = 8`；`[7:0]` → `[WIDTH-1:0]`
2. `tb/counter_scoreboard.sv`：加 `parameter WIDTH = 8`；加 `localparam MAX_COUNT = (2**WIDTH) - 1`；所有 `[7:0]` → `[WIDTH-1:0]`；`255` → `MAX_COUNT`
3. `tb/counter_environment.sv`：加 `parameter WIDTH = 8`；`count_out [7:0]` → `[WIDTH-1:0]`
4. `tb/counter_tb_all.sv`：同步以上三個模組的合併版本
5. `tb/counter_tb.sv`：無需改動（已有 `parameter WIDTH = 8`，`count_out` 已為 `[WIDTH-1:0]`）

### 驗證
- 需重新在 EDA Playground 跑通，確認 `=== TEST PASSED ===` 仍成立
- 建議測試 WIDTH=4 與 WIDTH=8，確認環繞邏輯正確（4-bit: 15→0, 0→15）

### 2026-12-15 | v1.1 C-11 導向測試 + 邊界測試

**目標**：在 `counter_transaction` 加入 `test_mode` 輸入，支援導向測試序列（非純隨機），涵蓋上數環繞、下數環繞、保持、模式切換等邊界情況。

### 執行動作
1. `tb/counter_transaction.sv`：加 `input logic test_mode`；新增 `create_directed_transaction()` task，預定義 15 筆導向序列（up×3, down×3, hold×2, up×2, down×2, up×1, down×1, hold×1）；`get_transaction()` 根據 `test_mode` 分派 random 或 directed
2. `tb/counter_tb.sv`：加 `logic test_mode` 寄存器，預設 `test_mode = 0`（隨機，向後相容）；實例化 `counter_transaction` 時連接 `.test_mode(test_mode)`
3. `tb/counter_tb_all.sv`：同步以上兩個模組的合併版本
4. `counter_driver`、`counter_environment`：**無需改動**（介面不變，`get_transaction` 簽名相同）

### 驗證方式
- **隨機模式（預設）**：`test_mode = 0`，行為與 v1.0/v1.1 C-10 相同
- **導向模式**：在 `counter_tb.sv` 初始區塊設 `test_mode = 1`，或在 EDA Playground 貼上後手動改為 1
- 需在 EDA Playground 跑通，確認 `=== TEST PASSED ===` 仍成立

### 2026-12-15 | v1.1 C-12 SVA 協定檢查器 — 移至 v2.0

**目標**：原計畫新建 `tb/counter_sva.sv`，用 `bind counter_dut` 綁定到 DUT，加入 7 項通用基礎 SVA 斷言。

### 執行動作與結果
1. 新建 `tb/counter_sva.sv`：7 項斷言（A1 reset 值、A2 hold、A3 上數、A4 下數、A5 上數環繞、A6 下數環繞、A7 範圍檢查）
2. `tb/counter_tb_all.sv`：加入 `counter_sva` 模組與 `bind` 語句
3. **EDA Playground 編譯失敗**：`concurrent_assertion_item not supported` — Icarus Verilog 不支援 SVA
4. **決策**：移除 `counter_sva.sv` 與 `counter_tb_all.sv` 中的 SVA 內容，C-12 移至 v2.0（需 VCS/Questa 等 class-capable 模擬器）

## 2026-12-15 | v1.1 結案

**v1.1 已全部完成，E DA Playground 實測通過，可結案。**

### v1.1 完成項目
| Task | 內容 | 狀態 | 驗證結果 |
|------|------|------|----------|
| C-10 | WIDTH 參數化傳遞（monitor/scoreboard/environment） | ✅ 完成 | EDA Playground PASS，WIDTH=4 (15→0) 正確 |
| C-11 | 導向測試 + 邊界測試（test_mode=0/1） | ✅ 完成 | EDA Playground PASS，random + directed 均通過 |
| C-12 | SVA 協定檢查器 | ⏳ 移至 v2.0 | Icarus 不支援 SVA，需 VCS/Questa |

### 執行動作
1. `tb/counter_transaction.sv`：加入 `test_mode` 輸入，支援 random/directed 兩種模式
2. `tb/counter_tb.sv`：加入 `test_mode` 寄存器，預設 0（random，向後相容）
3. `tb/counter_tb_all.sv`：同步合併所有 TB 模組，方便 EDA Playground 一次貼上
4. `tb/counter_sva.sv`：**已刪除**（Icarus 不支援 SVA，移至 v2.0）
5. `AGENT.md` / `CHANGELOG.md` / `README.md` / `WORKLOG.md`：更新 v1.1 完成狀態與 v2.0 規劃

### EDA Playground 驗證
- 隨機模式（test_mode=0）：`=== TEST PASSED === PASS COUNT: 25`
- 導向模式（test_mode=1）：`=== TEST PASSED === PASS COUNT: 36`
- WIDTH=4：環繞 15→0、0→15 正確
- 波型截圖：`sim/waveforms/counter-1.1-width4.png`、`counter-1.1-width8.png`、`counter-1.1-testmode1.png`

## 2026-12-15 | README 精簡與 v1.1 結案記錄

**調整內容**：
1. 精簡 README 路線圖，移除大篇幅的 v2.0 C-01 ~ C-09 表格（需商業模擬器，無法驗證，放大篇幅無實質價值）
2. 加入「驗證覆蓋」表格，列出在 Icarus Verilog + EDA Playground 環境下已完成並通過的測試項目
3. v2.0 說明壓縮為一句話：需商業模擬器 VCS / Questa，無授權則無法驗證
4. 重點展示「現階段能做到且已測試通過」的內容

## 2026-12-15 | 工作流共識寫入 workspace AGENT.md

**調整內容**：
1. 將本次討論產出的驗證與文件呈現共識寫入 workspace 根目錄 `AGENT.md`：
   - Git 時機（強制）：驗證通過後才 Commit/Push，不提交未驗證程式碼
   - README 呈現重點：優先展示「已完成且可驗證」內容，路線圖精簡，v2.0 需商業工具只寫一句條件說明
   - 驗證覆蓋證據：Icarus 不支援 `covergroup`，改用「驗證覆蓋表格」代替百分比報告
   - 工具限制提醒表：Icarus / Verilator / Yosys 的不支援項目與對策
   - 每個 Repo 必備的可驗證證據表格（RTL 編譯、功能模擬、Scoreboard PASS、VCD 波型、Git Tag）
2. 此共識適用於所有 Side Project（UART / FIFO / Counter UVM / Stock Index），後續 Session 進入任何專案皆可直接參考。

### 其他文件檢查
- `Counter_uvm_1/README.md`：已精簡，加入驗證覆蓋表格 ✅
- `Counter_uvm_1/AGENT.md`：已更新 v1.1 完成狀態與 v2.0 分支策略 ✅
- `Counter_uvm_1/CHANGELOG.md`：已記錄 C-10/C-11/C-12 狀態 ✅
- `Counter_uvm_1/WORKLOG.md`：已記錄 v1.1 結案與本次調整 ✅
- `Counter_uvm_1/sim/waveforms/`：3 張 PNG 已 commit（width4、width8、testmode1）；另一張中文檔名 PNG 未 commit（使用者決定不紀錄）

### 待辦
- [ ] 啟動 v1.2：進階驗證（多 seed、覆蓋率、CI 腳本）- 視需要決定是否啟動

---

### 2026-12-09 | 專案結構標準化 + v1.0 文檔補齊

## 2026-12-09 | 專案結構標準化 + v1.0 文檔補齊

**目標**：把 Counter UVM 整理成可公開的面試作品集 Repo，保留可執行的 v1.0，補齊架構/波型/決策/除錯文檔。

### 思考過程
- 對齊 UART_1 / FIFO_1 已驗證的結構：`rtl/ tb/ uvmtb/ sim/ docs/ local_ref/`
- v1.0 是 module-based「類 UVM」平台，可執行且已驗證；class-based 草案因 Icarus 限制不可跑
- 決策：公開 Repo 只放可執行的 module-based 版本；class-based 草案放 `local_ref/legacy/class_based_draft/`，`uvmtb/` 放 v2.0 分層規劃
- README 走「展示而非說明」：概覽 → 亮點 → 決策 → 收斂 → 索引 → 路線圖 → 快速開始 → 結構

### 執行動作
1. 拆分 `counter_uvmbase_rtl_v1.0.sv` → `rtl/counter_dut.sv` + 6 個 `tb/` 元件
2. 拆分 `counter_uvmbase_tb_v1.0.sv` → `tb/counter_tb.sv`
3. 清理冗餘宣告：移除未使用的 `trans_id` 陣列、`en`/`mode` 暫存改 1 bit
4. 撰寫 `docs/architecture.md`、`waveform_analysis.md`、`design_decisions.md`、`debug_log.md`
5. 撰寫 README、CHANGELOG、WORKLOG、`uvmtb/README.md`、EDA Playground 模板
6. 舊版本、PPT、筆記、原始 GitHub README 移至 `local_ref/`

### 卡關 / 注意
- Icarus 無 class-based UVM → v1.0 以 module 映射，文檔明確標示工具限制
- Monitor 觀察延遲是 2 級（延遲暫存器 + 收集區塊），但 scoreboard 以同一串流預測，固定延遲會抵消
- `top_tb` 與 `env` 都在 `seq_done` 後等 10 拍；env 先印報告、top_tb 再 `$finish`，實測可正常輸出

### 待辦
- [ ] 截取 `sim/waveforms/` 9 張關鍵波型
- [ ] Git init / commit / tag `v1.0-counter-uvm-module` / force push
- [ ] 啟動 C-01：`uvm_sequence_item` transaction class

---

## 2025-09-07 | v1.0 清理與程式碼風格修正

### 修正
- 移除 `logic trans_id [0:255]`（未使用）
- `get_transaction()` 的 `en`/`mode` 輸出由 16-bit 改為 1-bit
- `counter_driver` 的 `local_en`/`local_mode` 改為 1-bit
- 確認 `fail_count=0` 不受影響

### 心得
位寬與實際訊號一致，log 與波型都更乾淨；不要為了「以後可能用到」保留死碼。

---

## 2025-08-28 | Environment 收尾控制

### 問題
測試跑完後 driver/monitor 仍在跳動，模擬時間浪費、log 尾端有雜訊。

### 解法
`counter_environment` 在 `wait(seq_done)` 後：
- `mon_enable_ctrl = 0`
- `start_seq_ctrl = 0`
- 等 10 拍 → `final_report()`

### 結果
活動在 `sequence_done` 後 1 拍內停止，報告只印一次。

---

## 2025-08-27 | Monitor 延遲對齊 + Driver 握手修正

### 問題 1：scoreboard 從第一筆就 fail
- 假設：monitor 把新 `en`/`mode` 與舊 `count_out` 配對
- 驗證：加入 `$display` 對照 `en`、`count_out`、`en_dly`、`count_out_dly`
- 修正：monitor 加 `en_dly`/`mode_dly`/`count_out_dly`，送出「輸入 + 其產生的計數」
- 結果：`fail_count=0`

### 問題 2：driver 重複驅動同一筆交易
- 假設：`driving_done` 未清除
- 修正：`else` 分支 `driving_done <= 0`
- 結果：15 筆交易、15 個唯一 `trans_id`

### 心得
Handshake 脈衝一定要有預設清除路徑；monitor 必須送出內部一致的 tuple。

---

## 2025-08-26 | Class-based 嘗試與 Module-based 轉向

### 嘗試
- `counter_uvm_interface.sv`（interface + modport）
- `counter_uvm_transaction.sv`（class + rand）
- `counter_uvm_driver.sv`（virtual interface）
- `counter_uvm_monitor.sv`、`counter_uvm_sequence.sv`、`counter_uvm_tb.sv`

### 結果
- Icarus Verilog 對 class / virtual interface 支援不足，elaboration 失敗
- 草案本身也有錯：`mono = new(interf)`、class handle 當 module instance 宣告、缺 scoreboard

### 決策
- v1.0 改為 module-based UVM 映射，先讓平台可跑、可驗證
- class-based 草案存 `local_ref/legacy/class_based_draft/`，列為 v2.0 目標

### 心得
工具限制不是放棄架構的理由；把概念映射到可執行的形式，遷移時再換回 class。

---

## 面試提示卡（私人備忘，不進 README）

| 題目 | 核心回答 |
|------|----------|
| **為什麼不用 class-based UVM？** | Icarus 不支援 class + virtual interface；v1.0 先用 module 映射保留分層與握手，v2.0 再遷移 |
| **Monitor 為什麼要延遲暫存器？** | DUT 計數在輸入後下一拍才更新；同時取樣會把新輸入配舊計數，tuple 不一致 |
| **Scoreboard 怎麼預測？** | 保存前一筆 `en`/`mode`/`count`，算出下一筆預期值，再與 monitor 的 `obs_count` 比對 |
| **握手怎麼避免重複驅動？** | `start_driving` 單拍請求、`driving_done` 單拍應答；driver 在 else 分支清除 ack |
| **怎麼確保測試乾淨結束？** | env 在 `sequence_done` 後關閉 monitor/sequence，等 10 拍再印報告 |
| **最難的 bug？** | scoreboard 時序錯位：monitor 取樣點與 DUT 更新點差一拍 → 延遲管線修正 |
| **v2.0 遷移重點？** | `uvm_sequence_item`、`uvm_driver` + `seq_item_port`、`analysis_port`、agent/env、covergroup、多 seed 回歸 |

---

## 範本（未來條目）

```markdown
## YYYY-MM-DD | Task <ID>: <Task Name>
**目標**: <具體目標>

### 思考過程
- 參考資料 / 規範 / 先前經驗
- 方案比較、關鍵決策

### 執行動作
1. 步驟 1
2. 步驟 2

### 卡關 / 除錯
- **問題**: 現象
- **假設**: 可能原因
- **驗證**: 波型、log、assert、AI
- **修正**: 解法
- **心得**: 學到什麼

### 待辦
- [ ] 項目 1

### Commit 規劃
- `<type>(<scope>): <subject>`

### AI 協助摘要
- 關鍵問答、生成代碼、除錯建議
```
