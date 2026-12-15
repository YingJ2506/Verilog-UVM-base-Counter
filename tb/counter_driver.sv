`timescale 1ns/1ps

// ============================================================
// counter_driver - drives en / mode into the DUT
//   Pulls one transaction from top_tb.trans_pool when
//   start_driving is asserted, then raises driving_done for
//   exactly one cycle (handshake back to the sequence).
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
