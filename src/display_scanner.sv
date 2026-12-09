// =============================================================================
// Module      : display_scanner
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Continuous 8-column time-division multiplexer for 8x8 matrix.
//               Runs concurrently with the main FSM while scan_en == 1 so the
//               display keeps refreshing cleanly even during PAUSED state.
//               Registered outputs (row_out, col_out) prevent output glitches.
// =============================================================================

module display_scanner #(
    parameter [15:0] SCAN_DIV = 16'd50000 // 50 MHz -> 1 ms/col (125 Hz full frame)
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        scan_en,
    input  logic [63:0] frame_data,
    output logic [7:0]  row_out,
    output logic [7:0]  col_out
);
    logic [15:0] scan_cnt;
    logic [2:0]  col_idx;
    logic [7:0]  cur_col_raw;
    logic [7:0]  col_onehot;

    // 8:1 column multiplexer + active-high one-hot column select
    always_comb begin
        cur_col_raw = 8'h00;
        col_onehot  = 8'h00;
        case (col_idx)
            3'd0:    begin cur_col_raw = frame_data[7:0];   col_onehot = 8'b0000_0001; end
            3'd1:    begin cur_col_raw = frame_data[15:8];  col_onehot = 8'b0000_0010; end
            3'd2:    begin cur_col_raw = frame_data[23:16]; col_onehot = 8'b0000_0100; end
            3'd3:    begin cur_col_raw = frame_data[31:24]; col_onehot = 8'b0000_1000; end
            3'd4:    begin cur_col_raw = frame_data[39:32]; col_onehot = 8'b0001_0000; end
            3'd5:    begin cur_col_raw = frame_data[47:40]; col_onehot = 8'b0010_0000; end
            3'd6:    begin cur_col_raw = frame_data[55:48]; col_onehot = 8'b0100_0000; end
            3'd7:    begin cur_col_raw = frame_data[63:56]; col_onehot = 8'b1000_0000; end
            default: begin cur_col_raw = 8'h00;             col_onehot = 8'b0000_0000; end
        endcase
    end

    // Column scan timer + registered glitch-free drivers
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_cnt <= 16'd0;
            col_idx  <= 3'd0;
            row_out  <= 8'h00;
            col_out  <= 8'h00;
        end else if (scan_en) begin
            if (scan_cnt >= (SCAN_DIV - 16'd1)) begin
                scan_cnt <= 16'd0;
                col_idx  <= col_idx + 3'd1;
            end else begin
                scan_cnt <= scan_cnt + 16'd1;
            end
            col_out <= col_onehot;
            row_out <= cur_col_raw;
        end else begin
            scan_cnt <= 16'd0;
            col_idx  <= 3'd0;
            row_out  <= 8'h00;
            col_out  <= 8'h00;
        end
    end

endmodule
