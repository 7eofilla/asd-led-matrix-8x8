// =============================================================================
// Module      : led_matrix_core
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Portable, vendor-free digital core (25 I/O pins total).
//               Compiles unchanged for FPGA wrapper (W12) and LibreLane ASIC
//               RTL-to-GDSII flow on Sky130 (W13).
// Architecture:
//   Control Path : 5-state enum-encoded FSM
//                  (IDLE, LOAD_CHAR, WAIT_SCROLL, SHIFT_COL, PAUSED)
//   Datapath     : font_rom (combinational LUT), 40-bit char_buf,
//                  64-bit frame_buf (8x8 shift register), parameterized
//                  scroll timer, and concurrent display_scanner.
// =============================================================================

module led_matrix_core #(
    parameter [15:0] SCAN_DIV        = 16'd50000,    // 50 MHz: 1 ms/col
    parameter [23:0] SCROLL_DIV_SLOW = 24'd10000000, // 50 MHz: 200 ms/col
    parameter [23:0] SCROLL_DIV_FAST = 24'd5000000   // 50 MHz: 100 ms/col
) (
    input  logic       clk,        // 50 MHz system clock
    input  logic       rst_n,      // Active-low asynchronous reset
    input  logic       en,         // 1 = run running text, 0 = IDLE
    input  logic       pause,      // 1 = pause scroll (keep refreshing)
    input  logic       msg_sel,    // 0 = "TELKOM  ", 1 = "ASD 26  "
    input  logic       speed_sel,  // 0 = slow (200 ms), 1 = fast (100 ms)
    output logic [7:0] row_out,    // Active LED rows (registered)
    output logic [7:0] col_out,    // Active LED column one-hot (registered)
    output logic [2:0] fsm_state   // Current FSM state code (0..4)
);
    // -------------------------------------------------------------------------
    // Control Path: 5-State Enum-Encoded FSM (meets >= 4 states requirement)
    // -------------------------------------------------------------------------
    typedef enum logic [2:0] {
        IDLE        = 3'd0,
        LOAD_CHAR   = 3'd1,
        WAIT_SCROLL = 3'd2,
        SHIFT_COL   = 3'd3,
        PAUSED      = 3'd4
    } state_t;

    state_t state, next_state;

    // -------------------------------------------------------------------------
    // Datapath Registers & Internal Signals
    // -------------------------------------------------------------------------
    logic [63:0] frame_buf;     // 8 columns x 8 rows display buffer
    logic [39:0] char_buf;      // 5 columns x 8 rows active character buffer
    logic [39:0] rom_glyph;     // Combinational bitmap from font_rom
    logic [2:0]  char_idx;      // Character index in message (0..7)
    logic [2:0]  col_in_char;   // Column within character (0..4 + 5=spacer)
    logic        msg_latched;   // Latched msg_sel to detect dynamic switch

    logic [23:0] scroll_cnt;
    logic [23:0] scroll_limit;
    logic        scroll_tick;
    logic [7:0]  next_col_pixel;
    logic        scanner_en;

    // -------------------------------------------------------------------------
    // Submodule Instantiations (Datapath)
    // -------------------------------------------------------------------------
    font_rom u_font_rom (
        .msg_sel      (msg_sel),
        .char_idx     (char_idx),
        .glyph_bitmap (rom_glyph)
    );

    display_scanner #(
        .SCAN_DIV (SCAN_DIV)
    ) u_display_scanner (
        .clk        (clk),
        .rst_n      (rst_n),
        .scan_en    (scanner_en),
        .frame_data (frame_buf),
        .row_out    (row_out),
        .col_out    (col_out)
    );

    // -------------------------------------------------------------------------
    // Combinational Datapath Control (Zero Latches)
    // -------------------------------------------------------------------------
    always_comb begin
        scroll_limit = speed_sel ? SCROLL_DIV_FAST : SCROLL_DIV_SLOW;
        scroll_tick  = (scroll_cnt >= (scroll_limit - 24'd1));

        // Select column 0..4 of active character, or blank spacer on col 5
        next_col_pixel = 8'h00;
        case (col_in_char)
            3'd0:    next_col_pixel = char_buf[7:0];
            3'd1:    next_col_pixel = char_buf[15:8];
            3'd2:    next_col_pixel = char_buf[23:16];
            3'd3:    next_col_pixel = char_buf[31:24];
            3'd4:    next_col_pixel = char_buf[39:32];
            default: next_col_pixel = 8'h00;
        endcase

        // Display scanner runs continuously in all active states (including PAUSED)
        scanner_en = (state != IDLE);
        fsm_state  = state;
    end

    // -------------------------------------------------------------------------
    // FSM Next-State Combinational Logic (Complete & Latch-Free)
    // -------------------------------------------------------------------------
    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (en) next_state = LOAD_CHAR;
                else    next_state = IDLE;
            end

            LOAD_CHAR: begin
                if (!en)        next_state = IDLE;
                else if (pause) next_state = PAUSED;
                else            next_state = WAIT_SCROLL;
            end

            WAIT_SCROLL: begin
                if (!en)                        next_state = IDLE;
                else if (pause)                 next_state = PAUSED;
                else if (msg_sel != msg_latched) next_state = LOAD_CHAR;
                else if (scroll_tick)           next_state = SHIFT_COL;
                else                            next_state = WAIT_SCROLL;
            end

            SHIFT_COL: begin
                if (!en)                      next_state = IDLE;
                else if (col_in_char == 3'd5) next_state = LOAD_CHAR;
                else                          next_state = WAIT_SCROLL;
            end

            PAUSED: begin
                if (!en)         next_state = IDLE;
                else if (!pause) next_state = WAIT_SCROLL;
                else             next_state = PAUSED;
            end

            default: begin
                next_state = IDLE;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Sequential Registers (Non-Blocking <= Only)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= IDLE;
            frame_buf   <= 64'h0000_0000_0000_0000;
            char_buf    <= 40'h00_00_00_00_00;
            char_idx    <= 3'd0;
            col_in_char <= 3'd0;
            msg_latched <= 1'b0;
            scroll_cnt  <= 24'd0;
        end else begin
            state <= next_state;

            case (state)
                IDLE: begin
                    frame_buf   <= 64'h0000_0000_0000_0000;
                    char_idx    <= 3'd0;
                    col_in_char <= 3'd0;
                    scroll_cnt  <= 24'd0;
                    msg_latched <= msg_sel;
                end

                LOAD_CHAR: begin
                    char_buf    <= rom_glyph;
                    col_in_char <= 3'd0;
                    scroll_cnt  <= 24'd0;
                    msg_latched <= msg_sel;
                end

                WAIT_SCROLL: begin
                    if (msg_sel != msg_latched) begin
                        // Restart cleanly from character 0 on dynamic message switch
                        char_idx    <= 3'd0;
                        col_in_char <= 3'd0;
                        scroll_cnt  <= 24'd0;
                    end else if (scroll_tick) begin
                        scroll_cnt  <= 24'd0;
                    end else if (!pause && en) begin
                        scroll_cnt  <= scroll_cnt + 24'd1;
                    end
                end

                SHIFT_COL: begin
                    if (en) begin
                        // Shift frame left by 1 column (new column enters rightmost col 7)
                        frame_buf <= {next_col_pixel, frame_buf[63:8]};

                        if (col_in_char == 3'd5) begin
                            col_in_char <= 3'd0;
                            char_idx    <= char_idx + 3'd1; // Wraps 7 -> 0 naturally
                        end else begin
                            col_in_char <= col_in_char + 3'd1;
                        end
                    end
                    scroll_cnt <= 24'd0;
                end

                PAUSED: begin
                    // Hold frame_buf, char_idx, col_in_char, and scroll_cnt unchanged
                    scroll_cnt <= scroll_cnt;
                end

                default: begin
                    scroll_cnt <= 24'd0;
                end
            endcase
        end
    end

endmodule
