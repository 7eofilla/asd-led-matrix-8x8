# FPGA Wrapper & Constraints (`fpga/`)

Folder ini mengisolasi seluruh komponen spesifik board/vendor (PLL/MMCM, *2-FF synchronizer*, adaptasi polaritas reset, dekoder 7-segment FSM, serta *pin & timing constraints*). Modul inti di [`../src/`](../src/) diinstansiasi utuh tanpa modifikasi.

## Pemetaan I/O Board

| Fungsi | Port Wrapper | DE1-SoC (Cyclone V) | Basys-3 (Artix-7) |
|---|---|---|---|
| Clock osilator | `board_clk` | `CLOCK_50` (`PIN_AF14`, 50 MHz) | `W5` (100 MHz → MMCM 50 MHz) |
| Reset | `btn_rst` | `KEY[0]` (`PIN_AA14`, *active-low*) | `BTNC` (`U18`, *active-high*) |
| Enable (`en`) | `sw[0]` | `SW[0]` (`PIN_AB12`) | `SW0` (`V17`) |
| Pause (`pause`) | `sw[1]` | `SW[1]` (`PIN_AC12`) | `SW1` (`V16`) |
| Pesan (`msg_sel`) | `sw[2]` | `SW[2]` (`PIN_AF9`) | `SW2` (`W16`) |
| Kecepatan (`speed_sel`) | `sw[3]` | `SW[3]` (`PIN_AF10`) | `SW3` (`W17`) |
| Baris LED 8×8 | `led_row[7:0]` | `LEDR[7:0]` | `LED[7:0]` |
| Kolom LED 8×8 (*one-hot*) | `led_col[7:0]` | `GPIO_0[7:0]` | `LED[14:8]`, `JA[0]` |
| Indikator PLL Lock | `led_locked` | `LEDR[9]` (`PIN_Y21`) | `LED[15]` (`L1`) |
| Status FSM 7-Segment | `hex0_n[6:0]` | `HEX0` (`0`=IDLE, `2`=WAIT, `4`=PAUSED) | Digit kanan (`an_n = 4'b1110`) |

## Hasil Kompilasi Resmi (Quartus Prime Lite 25.1std — DE1-SoC Cyclone V `5CSEMA5F31C6`)

| Metrik | Hasil | Sumber Laporan |
|---|---|---|
| **Compilation Status** | **Successful (0 errors)** | [`output_files/led_matrix_de1soc.flow.rpt`](output_files/led_matrix_de1soc.flow.rpt) |
| **Logic Utilization (ALMs)** | **156 / 32,070 (< 1%)** | [`output_files/led_matrix_de1soc.fit.summary`](output_files/led_matrix_de1soc.fit.summary) |
| **Total Registers (FF)** | **187** | [`output_files/led_matrix_de1soc.fit.summary`](output_files/led_matrix_de1soc.fit.summary) |
| **Block Memory / DSP** | **0 / 0 (0%)** | [`output_files/led_matrix_de1soc.fit.summary`](output_files/led_matrix_de1soc.fit.summary) |
| **PLLs Used** | **1 / 6 (17%)** (`altpll`) | [`output_files/led_matrix_de1soc.fit.summary`](output_files/led_matrix_de1soc.fit.summary) |
| **Board I/O Pins (Wrapper)** | **34 / 457 (7%)** *(core = 25 pin)* | [`output_files/led_matrix_de1soc.fit.summary`](output_files/led_matrix_de1soc.fit.summary) |
| **$F_{\max}$ (Slow 1100mV 85°C / 0°C)** | **199.52 MHz** / **197.28 MHz** *(target 50 MHz)* | [`output_files/led_matrix_de1soc.sta.rpt`](output_files/led_matrix_de1soc.sta.rpt) |
| **Worst-Case Setup / Hold Slack** | **+14.931 ns** / **+0.171 ns** *(TNS = 0.000 ns)* | [`output_files/led_matrix_de1soc.sta.summary`](output_files/led_matrix_de1soc.sta.summary) |
| **Synchronizer Chains (Metastability)** | **4 chains (shortest = 2 registers)** | Quartus Timing Analyzer (`input_sync`) |
| **Bitstream** | `output_files/led_matrix_de1soc.sof` | [`output_files/led_matrix_de1soc.sof`](output_files/led_matrix_de1soc.sof) |

## Kompilasi & Output Laporan

* **Intel Altera DE1-SoC (Quartus Prime):**
  ```bash
  quartus_sh -t fpga/build_quartus.tcl
  ```
  Output di `fpga/output_files/`: bitstream `led_matrix_de1soc.sof`, utilisasi ALM/Register (`led_matrix_de1soc.fit.summary`), dan $F_{\max}$/slack (`led_matrix_de1soc.sta.rpt`).

* **AMD Xilinx Basys-3 (Vivado):**
  ```bash
  vivado -mode batch -source fpga/build_vivado.tcl
  ```
  Output di `fpga/vivado_out/`: bitstream `led_matrix_basys3.bit`, utilisasi LUT/Register (`utilization.rpt`), dan WNS (`timing_summary.rpt`).
