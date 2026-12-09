// =============================================================================
// Module      : led_matrix_fpga_top
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Top-level FPGA board wrapper holding all board/vendor code:
//               PLL/MMCM, 2-FF switch synchronizer, reset polarity adapter,
//               and 7-segment FSM state display. Instantiates src/led_matrix_core
//               100% UNCHANGED!
//
// Switch Mapping (sw[3:0]):
//   sw[0] : en        (0 = IDLE, 1 = jalan)
//   sw[1] : pause     (0 = jalan, 1 = PAUSED)
//   sw[2] : msg_sel   (0 = "TELKOM  ", 1 = "ASD 26  ")
//   sw[3] : speed_sel (0 = lambat 200ms, 1 = cepat 100ms)
// =============================================================================

module led_matrix_fpga_top #(
    parameter [0:0] BTN_ACTIVE_LOW = 1'b1 // 1 = DE1-SoC KEY[0], 0 = Basys-3 BTNC
) (
    input  logic       board_clk,   // 50 MHz (DE1-SoC) or 100 MHz (Basys-3)
    input  logic       btn_rst,     // Reset push button
    input  logic [3:0] sw,          // 4 slide switches (en, pause, msg, speed)
    output logic [7:0] led_row,     // Matrix rows -> LED[7:0] / GPIO
    output logic [7:0] led_col,     // Matrix cols -> GPIO / LED[15:8]
    output logic       led_locked,  // PLL/MMCM lock LED
    output logic [6:0] hex0_n,      // Active-low 7-segment displaying FSM (0..4)
    output logic [3:0] an_n         // Active-low 7-seg anode enable (Basys-3)
);
    logic       sys_clk;
    logic       pll_locked;
    logic       rst_active;
    logic       sys_rst_n;
    logic [3:0] sw_sync;
    logic [2:0] core_fsm_state;

    // Normalize push-button polarity inside wrapper
    assign rst_active = BTN_ACTIVE_LOW ? ~btn_rst : btn_rst;

    // Isolated vendor clock generator (outputs 50 MHz sys_clk)
    tech_clk_gen u_clk_gen (
        .ref_clk (board_clk),
        .rst_in  (rst_active),
        .sys_clk (sys_clk),
        .locked  (pll_locked)
    );

    // Hold core in reset until button released AND clock PLL is locked
    assign sys_rst_n  = (~rst_active) & pll_locked;
    assign led_locked = pll_locked;
    assign an_n       = 4'b1110; // Enable rightmost 7-seg digit (Basys-3)

    // Synchronize asynchronous board switches into 50 MHz domain
    input_sync #(.WIDTH(4)) u_sw_sync (
        .clk      (sys_clk),
        .rst_n    (sys_rst_n),
        .async_in (sw),
        .sync_out (sw_sync)
    );

    // -------------------------------------------------------------------------
    // Instantiate UNCHANGED Portable Core (src/led_matrix_core.sv)
    // -------------------------------------------------------------------------
    led_matrix_core u_core (
        .clk       (sys_clk),
        .rst_n     (sys_rst_n),
        .en        (sw_sync[0]),
        .pause     (sw_sync[1]),
        .msg_sel   (sw_sync[2]),
        .speed_sel (sw_sync[3]),
        .row_out   (led_row),
        .col_out   (led_col),
        .fsm_state (core_fsm_state)
    );

    // Active-low 7-segment decoder for live FSM state display (0..4)
    always_comb begin
        hex0_n = 7'b111_1111;
        case (core_fsm_state)
            3'd0:    hex0_n = 7'b100_0000; // "0" = IDLE
            3'd1:    hex0_n = 7'b111_1001; // "1" = LOAD_CHAR
            3'd2:    hex0_n = 7'b010_0100; // "2" = WAIT_SCROLL
            3'd3:    hex0_n = 7'b011_0000; // "3" = SHIFT_COL
            3'd4:    hex0_n = 7'b001_1001; // "4" = PAUSED
            default: hex0_n = 7'b000_0110; // "E" = Invalid
        endcase
    end

endmodule
