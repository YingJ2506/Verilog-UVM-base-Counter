`timescale 1ns/1ps

// ============================================================
// counter_sva - SVA Protocol Checker for counter_dut (v1.1 C-12)
//   通用基礎斷言，不依賴特定測試向量，以後改功能時不需調整。
//   綁定到 counter_dut，在 DUT 內部訊號上直接檢查協定。
// ============================================================
module counter_sva #(
    parameter WIDTH = 8
)(
    input logic clk,
    input logic rst_n,
    input logic en,
    input logic mode,
    input logic [WIDTH-1:0] count_out
);
    localparam MAX_COUNT = (2**WIDTH) - 1;

    // ------------------------------------------------------------------
    // A1: Reset 後 count_out 必須為 0
    //     rst_n 為 0 時，下一個 posedge clk count_out 應為 0
    // ------------------------------------------------------------------
    assert_reset_value: assert property (
        @(posedge clk) disable iff (!rst_n)
        !$past(rst_n) |-> count_out == 0
    );

    // ------------------------------------------------------------------
    // A2: Hold 行為 — en=0 時，count_out 保持不變
    //     若 en=0，下一個 posedge clk count_out 應等於當前值
    // ------------------------------------------------------------------
    assert_hold: assert property (
        @(posedge clk) disable iff (!rst_n)
        (en == 0) |=> count_out == $past(count_out)
    );

    // ------------------------------------------------------------------
    // A3: 上數 — en=1, mode=1 且未環繞時，count_out 應 +1
    // ------------------------------------------------------------------
    assert_up_count: assert property (
        @(posedge clk) disable iff (!rst_n)
        (en == 1 && mode == 1 && count_out != MAX_COUNT) |=> 
            count_out == $past(count_out) + 1
    );

    // ------------------------------------------------------------------
    // A4: 下數 — en=1, mode=0 且未環繞時，count_out 應 -1
    // ------------------------------------------------------------------
    assert_down_count: assert property (
        @(posedge clk) disable iff (!rst_n)
        (en == 1 && mode == 0 && count_out != 0) |=> 
            count_out == $past(count_out) - 1
    );

    // ------------------------------------------------------------------
    // A5: 上數環繞 — en=1, mode=1, count_out=MAX_COUNT 時，下一拍應為 0
    // ------------------------------------------------------------------
    assert_wrap_up: assert property (
        @(posedge clk) disable iff (!rst_n)
        (en == 1 && mode == 1 && count_out == MAX_COUNT) |=> count_out == 0
    );

    // ------------------------------------------------------------------
    // A6: 下數環繞 — en=1, mode=0, count_out=0 時，下一拍應為 MAX_COUNT
    // ------------------------------------------------------------------
    assert_wrap_down: assert property (
        @(posedge clk) disable iff (!rst_n)
        (en == 1 && mode == 0 && count_out == 0) |=> count_out == MAX_COUNT
    );

    // ------------------------------------------------------------------
    // A7: count_out 永不超出範圍
    // ------------------------------------------------------------------
    assert_range: assert property (
        @(posedge clk) disable iff (!rst_n)
        count_out <= MAX_COUNT
    );
endmodule

// ----------------------------------------------------------------------
// Bind 到 counter_dut
// ----------------------------------------------------------------------
bind counter_dut counter_sva #(.WIDTH(8)) sva_inst(
    .clk      (clk),
    .rst_n    (rst_n),
    .en       (en),
    .mode     (mode),
    .count_out(count_out)
);
