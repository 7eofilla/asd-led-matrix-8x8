// =============================================================================
// Module      : input_sync (FPGA Wrapper Only)
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : 2-FF synchronizer for asynchronous slide switches on FPGA board.
// =============================================================================

module input_sync #(
    parameter integer WIDTH = 4
) (
    input  logic             clk,
    input  logic             rst_n,
    input  logic [WIDTH-1:0] async_in,
    output logic [WIDTH-1:0] sync_out
);
    logic [WIDTH-1:0] ff1;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ff1      <= {WIDTH{1'b0}};
            sync_out <= {WIDTH{1'b0}};
        end else begin
            ff1      <= async_in;
            sync_out <= ff1;
        end
    end

endmodule
