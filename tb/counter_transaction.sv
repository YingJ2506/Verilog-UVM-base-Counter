`timescale 1ns/1ps

// ============================================================
// counter_transaction - transaction pool / factory (v1.0)
//   Module-based stand-in for a UVM sequence item + factory.
//   Each create_random_transaction() consumes one pool slot and
//   randomizes en / mode with $urandom.
//   test_mode=1: directed test sequence (boundary / edge cases).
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
