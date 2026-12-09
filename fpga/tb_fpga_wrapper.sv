// =============================================================================
// Testbench   : tb_fpga_wrapper
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Smoke test verifying led_matrix_fpga_top wrapper:
//               - Active-low reset & PLL lock gating
//               - 2-FF switch synchronizer
//               - Live 7-segment FSM state display (0=IDLE, 2=WAIT, 4=PAUSED)
// =============================================================================

`timescale 1ns / 1ps

module tb_fpga_wrapper;
    logic       board_clk;
    logic       btn_rst;
    logic [3:0] sw;

    logic [7:0] led_row;
    logic [7:0] led_col;
    logic       led_locked;
    logic [6:0] hex0_n;
    logic [3:0] an_n;

    integer errors;

    led_matrix_fpga_top #(
        .BTN_ACTIVE_LOW (1'b1)
    ) u_top (
        .board_clk  (board_clk),
        .btn_rst    (btn_rst),
        .sw         (sw),
        .led_row    (led_row),
        .led_col    (led_col),
        .led_locked (led_locked),
        .hex0_n     (hex0_n),
        .an_n       (an_n)
    );

    initial board_clk = 1'b0;
    always #10 board_clk = ~board_clk; // 50 MHz

    initial begin
        $dumpfile("fpga/fpga_wrapper.vcd");
        $dumpvars(0, tb_fpga_wrapper);

        errors  = 0;
        btn_rst = 1'b0;      // Active-low pressed (reset active)
        sw      = 4'b1000;   // speed=1, msg=0, pause=0, en=0

        repeat (4) @(posedge board_clk);
        #1;
        if (hex0_n !== 7'b100_0000 || led_locked !== 1'b0 || an_n !== 4'b1110) begin
            $display("[FAIL] Reset mismatch: hex0_n=%b locked=%b an_n=%b", hex0_n, led_locked, an_n);
            errors = errors + 1;
        end

        // Release reset -> IDLE ("0"), locked=1
        @(negedge board_clk);
        btn_rst = 1'b1;
        repeat (5) @(posedge board_clk);
        #1;
        if (hex0_n !== 7'b100_0000 || led_locked !== 1'b1) begin
            $display("[FAIL] IDLE mismatch: hex0_n=%b locked=%b", hex0_n, led_locked);
            errors = errors + 1;
        end

        // Turn ON en (sw[0]=1) -> LOAD_CHAR -> WAIT_SCROLL ("2")
        @(negedge board_clk);
        sw[0] = 1'b1;
        repeat (6) @(posedge board_clk);
        #1;
        if (hex0_n !== 7'b010_0100) begin
            $display("[FAIL] Expected WAIT_SCROLL (hex0_n=0100100), got %b", hex0_n);
            errors = errors + 1;
        end

        // Turn ON pause (sw[1]=1) -> PAUSED ("4")
        @(negedge board_clk);
        sw[1] = 1'b1;
        repeat (5) @(posedge board_clk);
        #1;
        if (hex0_n !== 7'b001_1001) begin
            $display("[FAIL] Expected PAUSED (hex0_n=0011001), got %b", hex0_n);
            errors = errors + 1;
        end

        // Turn OFF en (sw[0]=0) -> IDLE ("0")
        @(negedge board_clk);
        sw[0] = 1'b0;
        repeat (5) @(posedge board_clk);
        #1;
        if (hex0_n !== 7'b100_0000) begin
            $display("[FAIL] Expected return to IDLE (hex0_n=1000000), got %b", hex0_n);
            errors = errors + 1;
        end

        if (errors == 0) begin
            $display("[PASS] FPGA Wrapper Smoke Test PASSED (Reset, PLL Lock, 2-FF Sync, 7-Seg 0->2->4->0)!");
        end else begin
            $display("[FAIL] FPGA Wrapper Smoke Test failed with %0d errors.", errors);
        end

        #20;
        $finish;
    end

endmodule
