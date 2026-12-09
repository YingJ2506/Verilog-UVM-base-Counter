# WORKLOG - Counter UVM

> 每次工作結束前更新 | 記錄：思考過程、嘗試失敗方向、決策理由、AI 問答、卡關點

---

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
