// =============================================================================
// Module      : font_rom
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Pure combinational 5x8 Font ROM for 2 preset messages:
//                 msg_sel = 0 : "TELKOM  "
//                 msg_sel = 1 : "ASD 26  "
//               Uses only combinational LUT (case), zero BRAM/SRAM macros ->
//               100% portable for both FPGA and LibreLane ASIC flow.
// Encoding    : glyph_bitmap = {col4, col3, col2, col1, col0}
//               Each column is 8 bits: bit 0 = top row (Row 0), bit 7 = Row 7.
// =============================================================================

module font_rom (
    input  logic        msg_sel,
    input  logic [2:0]  char_idx,
    output logic [39:0] glyph_bitmap
);
    // 12 unique characters used across both preset messages
    localparam [3:0] CH_SPACE = 4'd0;
    localparam [3:0] CH_T     = 4'd1;
    localparam [3:0] CH_E     = 4'd2;
    localparam [3:0] CH_L     = 4'd3;
    localparam [3:0] CH_K     = 4'd4;
    localparam [3:0] CH_O     = 4'd5;
    localparam [3:0] CH_M     = 4'd6;
    localparam [3:0] CH_A     = 4'd7;
    localparam [3:0] CH_S     = 4'd8;
    localparam [3:0] CH_D     = 4'd9;
    localparam [3:0] CH_2     = 4'd10;
    localparam [3:0] CH_6     = 4'd11;

    logic [3:0] char_code;

    // Stage 1: Map (msg_sel, char_idx) -> 4-bit character code
    always_comb begin
        char_code = CH_SPACE;
        case ({msg_sel, char_idx})
            // Message 0: "TELKOM  "
            4'b0_000: char_code = CH_T;
            4'b0_001: char_code = CH_E;
            4'b0_010: char_code = CH_L;
            4'b0_011: char_code = CH_K;
            4'b0_100: char_code = CH_O;
            4'b0_101: char_code = CH_M;
            4'b0_110: char_code = CH_SPACE;
            4'b0_111: char_code = CH_SPACE;

            // Message 1: "ASD 26  "
            4'b1_000: char_code = CH_A;
            4'b1_001: char_code = CH_S;
            4'b1_010: char_code = CH_D;
            4'b1_011: char_code = CH_SPACE;
            4'b1_100: char_code = CH_2;
            4'b1_101: char_code = CH_6;
            4'b1_110: char_code = CH_SPACE;
            4'b1_111: char_code = CH_SPACE;

            default:  char_code = CH_SPACE;
        endcase
    end

    // Stage 2: Map 4-bit character code -> 5x8 bitmap (40 bits)
    always_comb begin
        glyph_bitmap = 40'h00_00_00_00_00;
        case (char_code)
            CH_SPACE: glyph_bitmap = {8'h00, 8'h00, 8'h00, 8'h00, 8'h00};
            CH_T:     glyph_bitmap = {8'h01, 8'h01, 8'h7F, 8'h01, 8'h01};
            CH_E:     glyph_bitmap = {8'h41, 8'h49, 8'h49, 8'h49, 8'h7F};
            CH_L:     glyph_bitmap = {8'h40, 8'h40, 8'h40, 8'h40, 8'h7F};
            CH_K:     glyph_bitmap = {8'h41, 8'h22, 8'h14, 8'h08, 8'h7F};
            CH_O:     glyph_bitmap = {8'h3E, 8'h41, 8'h41, 8'h41, 8'h3E};
            CH_M:     glyph_bitmap = {8'h7F, 8'h02, 8'h0C, 8'h02, 8'h7F};
            CH_A:     glyph_bitmap = {8'h7E, 8'h09, 8'h09, 8'h09, 8'h7E};
            CH_S:     glyph_bitmap = {8'h31, 8'h49, 8'h49, 8'h49, 8'h46};
            CH_D:     glyph_bitmap = {8'h1C, 8'h22, 8'h41, 8'h41, 8'h7F};
            CH_2:     glyph_bitmap = {8'h46, 8'h49, 8'h49, 8'h51, 8'h62};
            CH_6:     glyph_bitmap = {8'h30, 8'h49, 8'h49, 8'h4A, 8'h3C};
            default:  glyph_bitmap = 40'h00_00_00_00_00;
        endcase
    end

endmodule
