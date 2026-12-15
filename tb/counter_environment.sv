`timescale 1ns/1ps

// ============================================================
// counter_environment - wires the verification components
//   UVM env/build_phase equivalent: instantiates sequence,
//   driver and monitor, then runs the phase controller that
//   starts the sequence, enables the monitor, and shuts both
//   down after sequence_done.
// ============================================================
module counter_environment #(
    parameter WIDTH = 8
)(
    input  logic             clk,
    input  logic             rst_n,
    output logic             en,
    output logic             mode,
    input  logic [WIDTH-1:0] count_out
);
    // Handshake / control
    logic start_seq, seq_done, start_drv, drv_done;
    logic mon_enable;

    logic start_seq_ctrl, mon_enable_ctrl;

    assign start_seq  = start_seq_ctrl;
    assign mon_enable = mon_enable_ctrl;

    // Sequence (as sequencer + sequence body)
    counter_sequence seq_inst(
        .clk           (clk),
        .rst_n         (rst_n),
        .start_sequence(start_seq),
        .sequence_done (seq_done),
        .start_driving (start_drv),
        .driving_done  (drv_done)
    );

    // Driver
    counter_driver drv_inst(
        .clk           (clk),
        .rst_n         (rst_n),
        .en            (en),
        .mode          (mode),
        .start_driving (start_drv),
        .driving_done  (drv_done)
    );

    // Monitor
    counter_monitor mon_inst(
        .clk              (clk),
        .rst_n            (rst_n),
        .en               (en),
        .mode             (mode),
        .count_out        (count_out),
        .monitoring_enable(mon_enable)
    );

    // Environment control - UVM run_phase equivalent
    initial begin
        mon_enable_ctrl = 0;
        start_seq_ctrl  = 0;

        wait (rst_n);
        repeat (2) @(posedge clk);

        $display("[ENV] Starting test environment...");
        mon_enable_ctrl = 1;
        start_seq_ctrl  = 1;

        wait (seq_done);

        // Clean shutdown: stop monitor and sequence after the test
        mon_enable_ctrl = 0;
        start_seq_ctrl  = 0;

        repeat (10) @(posedge clk);
        $display("[ENV] Test environment completed");

        // extract_phase / check_phase / report_phase equivalent
        counter_tb.scoreboard.final_report();
    end
endmodule
