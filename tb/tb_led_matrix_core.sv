// =============================================================================
// Testbench   : tb_led_matrix_core
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Self-checking testbench (black-box, reusable for RTL & GLS).
//               Tests 5 scenarios against Python Golden Model
//               (tb/expected_frames.hex), verifies 100% FSM state coverage
//               (5/5 states), checks continuous column refresh during PAUSED,
//               prints live 8x8 ASCII LED frames (#/.), and dumps VCD waveform.
// =============================================================================

`timescale 1ns / 1ps

module tb_led_matrix_core;
    // Parameter simulasi (sama dengan tb/golden_model.py)
    localparam [15:0] SIM_SCAN_DIV        = 16'd4;
    localparam [23:0] SIM_SCROLL_DIV_SLOW = 24'd8;
    localparam [23:0] SIM_SCROLL_DIV_FAST = 24'd4;

    // Sinyal DUT (25 pin sesuai spesifikasi W11)
    logic       clk;
    logic       rst_n;
    logic       en;
    logic       pause;
    logic       msg_sel;
    logic       speed_sel;

    logic [7:0] row_out;
    logic [7:0] col_out;
    logic [2:0] fsm_state;

    // Frame 64-bit acuan dari Python Golden Model (tb/expected_frames.hex)
    logic [63:0] expected_frames [0:2];
    logic [7:0]  virtual_matrix  [0:7];
    logic [63:0] captured_frame;

    // Tracker coverage & hasil uji
    logic [4:0] state_hit;
    logic [7:0] col_seen;
    integer     pass_tests;
    integer     fail_tests;
    integer     i;

    // -------------------------------------------------------------------------
    // Instansiasi Portable Core DUT
    // -------------------------------------------------------------------------
    led_matrix_core #(
        .SCAN_DIV        (SIM_SCAN_DIV),
        .SCROLL_DIV_SLOW (SIM_SCROLL_DIV_SLOW),
        .SCROLL_DIV_FAST (SIM_SCROLL_DIV_FAST)
    ) u_dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .en        (en),
        .pause     (pause),
        .msg_sel   (msg_sel),
        .speed_sel (speed_sel),
        .row_out   (row_out),
        .col_out   (col_out),
        .fsm_state (fsm_state)
    );

    // Clock sistem 50 MHz (periode 20 ns -> toggle tiap 10 ns)
    initial clk = 1'b0;
    always #10 clk = ~clk;

    // Helper: jalankan n siklus clock, catat state FSM & rekonstruksi pin 8x8
    task step_cycles;
        input integer n;
        integer k;
        begin
            for (k = 0; k < n; k = k + 1) begin
                @(posedge clk);
                #1;
                if (fsm_state < 3'd5) begin
                    state_hit[fsm_state] = 1'b1;
                end
                col_seen = col_seen | col_out;
                if (col_out != 8'h00) begin
                    case (col_out)
                        8'b0000_0001: virtual_matrix[0] = row_out;
                        8'b0000_0010: virtual_matrix[1] = row_out;
                        8'b0000_0100: virtual_matrix[2] = row_out;
                        8'b0000_1000: virtual_matrix[3] = row_out;
                        8'b0001_0000: virtual_matrix[4] = row_out;
                        8'b0010_0000: virtual_matrix[5] = row_out;
                        8'b0100_0000: virtual_matrix[6] = row_out;
                        8'b1000_0000: virtual_matrix[7] = row_out;
                        default: ;
                    endcase
                end
            end
        end
    endtask

    // Helper: cetak matriks LED 8x8 ke konsol (# = LED nyala, . = LED mati)
    task print_ascii_matrix;
        input [8*44-1:0] title;
        integer r, c;
        begin
            $display("  %0s", title);
            $display("  +--------+");
            for (r = 0; r < 8; r = r + 1) begin
                $write("  |");
                for (c = 0; c < 8; c = c + 1) begin
                    if (virtual_matrix[c][r]) $write("#");
                    else                      $write(".");
                end
                $display("|");
            end
            $display("  +--------+");
        end
    endtask

    // Helper: bandingkan frame 8x8 hasil DUT melawan Python Golden Model
    task check_frame;
        input integer    idx;
        input [8*44-1:0] label;
        begin
            captured_frame = {
                virtual_matrix[7], virtual_matrix[6], virtual_matrix[5], virtual_matrix[4],
                virtual_matrix[3], virtual_matrix[2], virtual_matrix[1], virtual_matrix[0]
            };
            if (captured_frame === expected_frames[idx]) begin
                $display("[PASS] %0s | Frame = 0x%016h", label, captured_frame);
                pass_tests = pass_tests + 1;
            end else begin
                $display("[FAIL] %0s | GOT=0x%016h EXP=0x%016h", label, captured_frame, expected_frames[idx]);
                fail_tests = fail_tests + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Skenario Uji Utama (5 Skenario -> 100% Fitur & 5/5 State FSM)
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("tb/led_matrix.vcd");
        $dumpvars(0, tb_led_matrix_core);
        $readmemh("tb/expected_frames.hex", expected_frames);

        pass_tests = 0;
        fail_tests = 0;
        state_hit  = 5'b00000;
        col_seen   = 8'h00;
        for (i = 0; i < 8; i = i + 1) virtual_matrix[i] = 8'h00;

        // Nilai awal input
        rst_n     = 1'b0;
        en        = 1'b0;
        pause     = 1'b0;
        msg_sel   = 1'b0;
        speed_sel = 1'b1;

        $display("=====================================================================");
        $display(" SELF-CHECKING TESTBENCH: led_matrix_core (50 MHz, 8x8 LED Matrix)");
        $display("=====================================================================");

        // --- TEST 1: Reset & IDLE ---
        step_cycles(3);
        @(negedge clk); rst_n = 1'b1;
        step_cycles(4);
        if (fsm_state === 3'd0 && row_out === 8'h00 && col_out === 8'h00) begin
            $display("[PASS] Test 1: Reset & IDLE (row_out=0x00, col_out=0x00)");
            pass_tests = pass_tests + 1;
        end else begin
            $display("[FAIL] Test 1: state=%0d row=%02h col=%02h", fsm_state, row_out, col_out);
            fail_tests = fail_tests + 1;
        end

        // --- TEST 2 & 3a: Scroll Kiri "TELKOM  " (Fast) + PAUSED & Refresh Check ---
        @(negedge clk);
        en        = 1'b1;
        pause     = 1'b0;
        msg_sel   = 1'b0; // "TELKOM  "
        speed_sel = 1'b1; // Fast
        step_cycles(70);

        @(negedge clk);
        pause    = 1'b1;
        col_seen = 8'h00;
        step_cycles(36); // > 32 siklus = 1 scan penuh semua 8 kolom saat PAUSED

        if (fsm_state === 3'd4 && col_seen === 8'hFF) begin
            $display("[PASS] Test 3a: Masuk PAUSED & seluruh 8 kolom tetap me-refresh (col_seen=0xFF)");
            pass_tests = pass_tests + 1;
        end else begin
            $display("[FAIL] Test 3a: state=%0d col_seen=%02h", fsm_state, col_seen);
            fail_tests = fail_tests + 1;
        end
        check_frame(0, "Test 3b: Frame 'TELKOM' (Fast) vs Golden");
        print_ascii_matrix("Tampilan 8x8: 'TELKOM' (Fast Scroll)");

        // --- TEST 3b: Resume pada Kecepatan Lambat (speed_sel = 0) ---
        @(negedge clk);
        pause     = 1'b0;
        speed_sel = 1'b0; // Slow
        step_cycles(30);

        @(negedge clk);
        pause = 1'b1;
        step_cycles(36);
        check_frame(1, "Test 3c: Frame 'TELKOM' (Slow) vs Golden");

        // --- TEST 4: Ganti Pesan Dinamis ke "ASD 26  " (msg_sel = 1) ---
        @(negedge clk);
        pause     = 1'b0;
        msg_sel   = 1'b1; // "ASD 26  "
        speed_sel = 1'b1; // Fast
        step_cycles(65);

        @(negedge clk);
        pause = 1'b1;
        step_cycles(36);
        check_frame(2, "Test 4: Frame 'ASD 26' vs Golden Model");
        print_ascii_matrix("Tampilan 8x8: 'ASD 26' (Msg Switch)");

        // --- TEST 5: Matikan Enable (en = 0) -> Kembali ke IDLE ---
        @(negedge clk);
        en    = 1'b0;
        pause = 1'b0;
        step_cycles(5);
        if (fsm_state === 3'd0 && row_out === 8'h00 && col_out === 8'h00) begin
            $display("[PASS] Test 5: Disable en=0 kembali bersih ke IDLE");
            pass_tests = pass_tests + 1;
        end else begin
            $display("[FAIL] Test 5: state=%0d row=%02h col=%02h", fsm_state, row_out, col_out);
            fail_tests = fail_tests + 1;
        end

        // --- RINGKASAN CAKUPAN FSM (5/5 STATE) ---
        $display("\n=====================================================================");
        $display(" FSM STATE COVERAGE: state_hit = %b (target: 11111 = 5/5 = 100%%)", state_hit);
        $display("   IDLE(0)=%0b | LOAD_CHAR(1)=%0b | WAIT_SCROLL(2)=%0b | SHIFT_COL(3)=%0b | PAUSED(4)=%0b",
                 state_hit[0], state_hit[1], state_hit[2], state_hit[3], state_hit[4]);
        $display("---------------------------------------------------------------------");
        if (fail_tests == 0 && state_hit === 5'b11111) begin
            $display(" [PASS] SEMUA %0d UJI LULUS & 100%% FSM STATE COVERAGE TERCAPAI!", pass_tests);
        end else begin
            $display(" [FAIL] Pass=%0d, Fail=%0d, state_hit=%b", pass_tests, fail_tests, state_hit);
        end
        $display("=====================================================================");

        #20;
        $finish;
    end

endmodule
