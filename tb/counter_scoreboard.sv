`timescale 1ns/1ps

// ============================================================
// counter_scoreboard - reference model + comparator (v1.0)
//   Predicts the next count from the previous observed inputs,
//   then compares against the count reported by the monitor.
//   pass_count / fail_count feed the final report.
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
