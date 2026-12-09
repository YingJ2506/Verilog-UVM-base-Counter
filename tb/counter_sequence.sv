`timescale 1ns/1ps

// ============================================================
// counter_sequence - test-flow controller (v1.0)
//   Stand-in for UVM sequence body(): issues 15 transactions
//   and synchronizes with the driver through start_driving /
//   driving_done.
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
