`timescale 1ns/1ps

// ============================================================
// counter_transaction - transaction pool / factory (v1.0)
//   Module-based stand-in for a UVM sequence item + factory.
//   Each create_random_transaction() consumes one pool slot and
//   randomizes en / mode with $urandom.
// ============================================================
module counter_transaction;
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

    // Stand-in for sequencer item hand-off
    task automatic get_transaction(output integer trans_id, output logic en, output logic mode);
        create_random_transaction(trans_id);
        en   = trans_en[trans_id];
        mode = trans_mode[trans_id];
    endtask
endmodule
