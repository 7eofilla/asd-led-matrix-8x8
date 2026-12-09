// =============================================================================
// Module      : tech_clk_gen (FPGA Wrapper Only — NOT part of ASIC core)
// Project     : LED Matrix 8x8 Running Text Controller (ACK3DAB3 - ASD)
// Description : Isolates vendor-specific PLL/MMCM primitives:
//               - TARGET_ALTERA : Cyclone V altpll (50 MHz -> 50 MHz)
//               - TARGET_XILINX : Artix-7 MMCME2_BASE (100 MHz -> 50 MHz) + BUFG
//               - Default       : Direct pass-through for simulation
// =============================================================================

module tech_clk_gen (
    input  logic ref_clk,
    input  logic rst_in,    // Active-high reset for PLL/MMCM
    output logic sys_clk,   // 50 MHz buffered system clock
    output logic locked
);

`ifdef TARGET_ALTERA
    logic [4:0] sub_wire_clk;
    assign sys_clk = sub_wire_clk[0];

    altpll #(
        .bandwidth_type         ("AUTO"),
        .clk0_divide_by         (1),
        .clk0_multiply_by       (1),
        .inclk0_input_frequency (20000), // 20,000 ps = 50 MHz
        .intended_device_family ("Cyclone V"),
        .operation_mode         ("NORMAL")
    ) u_altpll (
        .areset (rst_in),
        .inclk  ({1'b0, ref_clk}),
        .clk    (sub_wire_clk),
        .locked (locked)
    );

`elsif TARGET_XILINX
    logic clk_fb;
    logic clk_50m_unbuf;

    MMCME2_BASE #(
        .CLKIN1_PERIOD    (10.0), // 100 MHz Basys-3 oscillator
        .CLKFBOUT_MULT_F  (10.0), // VCO = 1000 MHz
        .CLKOUT0_DIVIDE_F (20.0)  // Output = 50 MHz
    ) u_mmcm (
        .CLKIN1   (ref_clk),
        .CLKFBIN  (clk_fb),
        .CLKFBOUT (clk_fb),
        .CLKOUT0  (clk_50m_unbuf),
        .LOCKED   (locked),
        .PWRDWN   (1'b0),
        .RST      (rst_in)
    );

    BUFG u_bufg (
        .I (clk_50m_unbuf),
        .O (sys_clk)
    );

`else
    assign sys_clk = ref_clk;
    assign locked  = ~rst_in;
`endif

endmodule
