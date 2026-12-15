`timescale 1ns/1ps

// ============================================================
// counter_tb - top-level testbench (v1.0)
//   Instantiates DUT, environment, transaction pool and
//   scoreboard; generates clock/reset; waits for the sequence
//   to finish, then drains 10 cycles and calls $finish.
// ============================================================
module counter_tb #(
    parameter WIDTH = 8
);
    logic             clk;
    logic             rst_n;
    logic             en;
    logic             mode;
    logic [WIDTH-1:0] count_out;
    logic             test_mode;  // 0: random (default), 1: directed boundary tests

    // DUT
    counter_dut dut(
        .clk      (clk),
        .rst_n    (rst_n),
        .en       (en),
        .mode     (mode),
        .count_out(count_out)
    );

    // Verification environment
    counter_environment env(
        .clk      (clk),
        .rst_n    (rst_n),
        .en       (en),
        .mode     (mode),
        .count_out(count_out)
    );

    // Transaction pool (factory stand-in)
    counter_transaction trans_pool(
        .test_mode(test_mode)
    );

    // Scoreboard
    counter_scoreboard scoreboard();

    initial begin
        $dumpfile("counter_tb.vcd");
        $dumpvars(0, counter_tb);
        $display("---Start TEST---");

        clk   = 0;
        rst_n = 0;
        test_mode = 0;   // default: random test; set to 1 for directed boundary tests
        repeat (2) @(posedge clk);

        rst_n = 1;
        repeat (2) @(posedge clk);

        wait (env.seq_done);

        repeat (10) @(posedge clk);
        $display("---End TEST---");
        $finish;
    end

    // Clock generation: 10 ns period
    always #5 clk = ~clk;
endmodule
