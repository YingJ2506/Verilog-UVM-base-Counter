`timescale 1ns/1ps

// ============================================================
// counter_monitor - observes DUT inputs and output
//   en_dly / mode_dly / count_out_dly form a 1-cycle pipeline
//   so the transaction handed to the scoreboard pairs the
//   inputs with the count they actually produced.
// ============================================================
module counter_monitor #(
    parameter WIDTH = 8
)(
    input logic             clk,
    input logic             rst_n,
    input logic             en,
    input logic             mode,
    input logic [WIDTH-1:0] count_out,
    input logic             monitoring_enable
);
    logic             en_dly, mode_dly;
    logic [WIDTH-1:0] count_out_dly;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            en_dly       <= 0;
            mode_dly     <= 0;
            count_out_dly <= 0;
        end else begin
            en_dly        <= en;
            mode_dly      <= mode;
            count_out_dly <= count_out;
        end
    end

    // Monitor data collection -> scoreboard
    always_ff @(posedge clk) begin
        if (rst_n && monitoring_enable) begin
            $display("[MONITOR] @%0t Observed: en=%0d, mode=%0d, count_out=%0d",
                     $time, en_dly, mode_dly, count_out_dly);

            counter_tb.scoreboard.add_observed_data(en_dly, mode_dly, count_out_dly);
        end
    end
endmodule
