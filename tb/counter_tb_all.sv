`timescale 1ns/1ps

// ============================================================
// counter_tb_all.sv - Combined Testbench for EDA Playground
//   Paste this ENTIRE file into the Testbench pane on EDA Playground
//   Paste rtl/counter_dut.sv into the Design pane
//   Language: SystemVerilog | Simulator: Icarus Verilog | EPWave: on
//   Compile options: -g2012
// ============================================================

// ============================================================
// 1. counter_transaction - transaction pool / factory (v1.0)
// ============================================================
module counter_transaction(
    input logic test_mode  // 0: random, 1: directed
);
    // Transaction storage (pool)
    logic trans_en   [0:255];
    logic trans_mode [0:255];

    integer current_trans_id;

    initial begin
        current_trans_id = 0;
    end

    // Stand-in for randomize()
    task automatic create_random_transaction(output integer trans_id);
        trans_id = current_trans_id;
        trans_en[trans_id]   = $urandom % 2;
        trans_mode[trans_id] = $urandom % 2;
        current_trans_id = current_trans_id + 1;
        $display("[TRANSACTION] Created trans_id=%0d, en=%0d, mode=%0d",
                 trans_id, trans_en[trans_id], trans_mode[trans_id]);
    endtask

    // Directed test sequence: 15 transactions covering boundary cases
    // idx:  0  1  2  3  4  5  6  7  8  9 10 11 12 13 14
    // en:   1  1  1  1  1  1  0  0  1  1  1  1  1  1  0
    // mode: 1  1  1  0  0  0  x  x  1  1  0  0  1  0  x
    // Cases: up×3, down×3, hold×2, up×2, down×2, up×1, down×1, hold×1
    task automatic create_directed_transaction(output integer trans_id, output logic en, output logic mode);
        trans_id = current_trans_id;
        case (trans_id)
            0: begin en = 1; mode = 1; end   // up
            1: begin en = 1; mode = 1; end   // up
            2: begin en = 1; mode = 1; end   // up
            3: begin en = 1; mode = 0; end   // down
            4: begin en = 1; mode = 0; end   // down
            5: begin en = 1; mode = 0; end   // down
            6: begin en = 0; mode = 0; end   // hold
            7: begin en = 0; mode = 0; end   // hold
            8: begin en = 1; mode = 1; end   // up
            9: begin en = 1; mode = 1; end   // up
            10: begin en = 1; mode = 0; end  // down
            11: begin en = 1; mode = 0; end  // down
            12: begin en = 1; mode = 1; end  // up
            13: begin en = 1; mode = 0; end  // down
            14: begin en = 0; mode = 0; end  // hold
            default: begin en = 0; mode = 0; end
        endcase
        trans_en[trans_id] = en;
        trans_mode[trans_id] = mode;
        current_trans_id = current_trans_id + 1;
        $display("[TRANSACTION] Directed trans_id=%0d, en=%0d, mode=%0d",
                 trans_id, en, mode);
    endtask

    // Stand-in for sequencer item hand-off
    task automatic get_transaction(output integer trans_id, output logic en, output logic mode);
        if (test_mode)
            create_directed_transaction(trans_id, en, mode);
        else
            create_random_transaction(trans_id);
        en   = trans_en[trans_id];
        mode = trans_mode[trans_id];
    endtask
endmodule


// ============================================================
// 2. counter_sequence - test-flow controller (v1.0)
// ============================================================
module counter_sequence(
    input  logic clk,
    input  logic rst_n,
    input  logic start_sequence,
    output logic sequence_done,
    output logic start_driving,
    input  logic driving_done
);
    integer seq_count;
    integer max_sequences;

    initial begin
        sequence_done = 0;
        start_driving  = 0;
        seq_count      = 0;
        max_sequences  = 15;

        wait (rst_n);
        repeat (2) @(posedge clk);

        // Ensure start_driving is low before the first transaction
        @(posedge clk) start_driving <= 0;

        while (seq_count < max_sequences) begin
            @(posedge clk) start_driving <= 1;
            $display("[SEQUENCE] Starting sequence %0d/%0d", seq_count + 1, max_sequences);

            wait (driving_done == 1);

            @(posedge clk) start_driving <= 0;
            seq_count = seq_count + 1;
        end

        @(posedge clk) sequence_done <= 1;
        $display("[SEQUENCE] All sequences completed");
    end
endmodule


// ============================================================
// 3. counter_driver - drives en / mode into the DUT (v1.0)
// ============================================================
module counter_driver(
    input  logic clk,
    input  logic rst_n,
    output logic en,
    output logic mode,
    input  logic start_driving,
    output logic driving_done
);
    integer trans_id;
    logic local_en, local_mode;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            en           <= 0;
            mode         <= 0;
            driving_done <= 0;
        end else if (start_driving == 1 && driving_done == 0) begin
            // Fetch next item from the transaction pool
            counter_tb.trans_pool.get_transaction(trans_id, local_en, local_mode);

            // Drive DUT inputs (UVM driver::drive_item equivalent)
            en   <= local_en;
            mode <= local_mode;
            $display("[DRIVER] @%0t Driving trans_id=%0d: en=%0d, mode=%0d",
                     $time, trans_id, local_en, local_mode);

            driving_done <= 1;
        end else begin
            driving_done <= 0;
        end
    end
endmodule


// ============================================================
// 4. counter_monitor - observes DUT inputs and output (v1.0)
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


// ============================================================
// 5. counter_scoreboard - reference model + comparator (v1.0)
// ============================================================
module counter_scoreboard #(
    parameter WIDTH = 8
);
    localparam MAX_COUNT = (2**WIDTH) - 1;

    logic [WIDTH-1:0] expected_count;
    logic [WIDTH-1:0] actual_count;
    logic             last_mode, last_en;
    logic [WIDTH-1:0] last_count;

    integer pass_count, fail_count;

    initial begin
        expected_count = 0;
        pass_count     = 0;
        fail_count     = 0;
        last_mode      = 0;  // default: down-count
        last_en        = 0;
        last_count     = 0;
    end

    // Called by the monitor once per observed cycle
    task automatic add_observed_data(input logic obs_en, input logic obs_mode, input logic [WIDTH-1:0] obs_count);
        // Step 1: predict from the previous observed inputs
        if (last_en == 1) begin
            if (last_mode == 1) begin
                expected_count = (last_count == MAX_COUNT) ? 0 : last_count + 1;
            end else begin
                expected_count = (last_count == 0) ? MAX_COUNT : last_count - 1;
            end
        end else begin
            expected_count = last_count;
        end

        // Step 2: compare when the DUT was enabled
        if (obs_en == 1 && last_en == 0) begin   // rising edge of en
            actual_count = obs_count;
            if (actual_count == expected_count) begin
                pass_count = pass_count + 1;
            end else begin
                fail_count = fail_count + 1;
                $display("[SCOREBOARD] At %0t FAILED | Expected:%0d, Actual:%0d",
                         $time, expected_count, actual_count);
            end
        end else if (obs_en == 1) begin          // en held high
            actual_count = obs_count;
            if (actual_count == expected_count) begin
                pass_count = pass_count + 1;
            end else begin
                fail_count = fail_count + 1;
                $display("[SCOREBOARD] At %0t FAILED | Expected:%0d, Actual:%0d",
                         $time, expected_count, actual_count);
            end
        end else begin                           // en low: hold, no check
            actual_count = obs_count;
        end

        // Step 3: remember observed inputs for the next prediction
        last_en    = obs_en;
        last_mode  = obs_mode;
        last_count = obs_count;
    endtask

    task automatic final_report();
        if (fail_count == 0)
            $display("[SCOREBOARD FINAL REPORT] === TEST PASSED === PASS COUNT: %0d", pass_count);
        else
            $display("[SCOREBOARD FINAL REPORT] === TEST FAILED === FAIL COUNT: %0d", fail_count);
    endtask
endmodule


// ============================================================
// 6. counter_environment - wires the verification components (v1.0)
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


// ============================================================
// 7. counter_tb - top-level testbench (v1.0)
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


// ============================================================
// 8. counter_sva - SVA Protocol Checker for counter_dut (v1.1 C-12)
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
    // ------------------------------------------------------------------
    assert_reset_value: assert property (
        @(posedge clk) disable iff (!rst_n)
        !$past(rst_n) |-> count_out == 0
    );

    // ------------------------------------------------------------------
    // A2: Hold 行為 — en=0 時，count_out 保持不變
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
