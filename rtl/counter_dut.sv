`timescale 1ns/1ps

// ============================================================
// counter_dut - 8-bit up/down counter (v1.0)
//   mode = 1 : count up,   wrap 255 -> 0
//   mode = 0 : count down, wrap 0 -> 255
//   en   = 0 : hold
//   rst_n    : asynchronous active-low reset
// ============================================================
module counter_dut #(
    parameter WIDTH = 8
)(
    input  logic             clk,
    input  logic             rst_n,
    input  logic             en,
    input  logic             mode,
    output logic [WIDTH-1:0] count_out
);
    localparam MAX_COUNT = (2**WIDTH) - 1;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count_out <= 0;
        end else if (en == 1) begin
            if (mode == 1) begin
                count_out <= (count_out == MAX_COUNT) ? 0 : count_out + 1;
            end else begin
                count_out <= (count_out == 0) ? MAX_COUNT : count_out - 1;
            end
        end
    end
endmodule
