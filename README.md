# LED Matrix 8×8 Running Text Controller

Tugas Besar mata kuliah **ACK3DAB3 — Aplikasi Sistem Digital**, S1 Teknik Komputer, Telkom University (Tema 07: *Human-Machine Interface*).

Desain ini mengimplementasikan kontroler teks berjalan pada LED Matrix 8×8 menggunakan RTL SystemVerilog portabel (*vendor-free*) di `src/` yang dikompilasi tanpa modifikasi untuk dua target:
1. **FPGA Prototyping:** Intel Altera DE1-SoC (Cyclone V `5CSEMA5F31C6`) menggunakan Quartus Prime Lite 25.1std.
2. **ASIC RTL-to-GDSII:** LibreLane pada Open PDK SkyWater Sky130 (`sky130A`, `sky130_fd_sc_hd`).

## Spesifikasi Utama

| Parameter | Nilai |
|---|---|
| Modul Top Core | `led_matrix_core` (`src/led_matrix_core.sv`) |
| Target Clock | 50 MHz ($T_{\text{clk}} = 20\text{ ns}$) |
| Pin I/O Core | 25 pin (6 input: `clk, rst_n, en, pause, msg_sel, speed_sel`; 19 output: `row_out[7:0], col_out[7:0], fsm_state[2:0]`) |
| Control Path | FSM 5 state (`typedef enum logic [2:0]`): `IDLE`, `LOAD_CHAR`, `WAIT_SCROLL`, `SHIFT_COL`, `PAUSED` |
| Fitur | 2 pesan preset (`"TELKOM  "`, `"ASD 26  "`), 2 kecepatan scroll (200 ms / 100 ms), *enable/idle*, *pause/resume* dengan refresh 8 kolom kontinu |
| Prioritas PPA | Area & Power (tanpa SRAM/BRAM macro) |
| Open PDK | Sky130 (`sky130A`) |

## Struktur Repositori

```text
.
├── src/                        # Portable core RTL (SystemVerilog, bebas vendor IP)
│   ├── font_rom.sv             #   LUT kombinasional 12 karakter (5x8)
│   ├── display_scanner.sv      #   Multiplexer 8 kolom kontinu (output registered)
│   └── led_matrix_core.sv      #   Top core: FSM 5 state, timer, frame_buf 64-bit
├── tb/                         # Verifikasi fungsional & waveform
│   ├── golden_model.py         #   Model referensi Python cycle-accurate
│   ├── tb_led_matrix_core.sv   #   Self-checking testbench (5 skenario, 100% FSM coverage)
│   ├── plot_vcd.py             #   Plotter waveform VCD ke PNG
│   ├── expected_frames.hex     #   3 frame 64-bit acuan dari Golden Model
│   ├── ascii_preview.txt       #   Pratinjau 8x8 ASCII dari Golden Model
│   ├── verilator_lint.log      #   Log Verilator -Wall (0 warnings, 0 errors)
│   ├── sim_pass.log            #   Log simulasi (6/6 PASS, state_hit=11111)
│   ├── led_matrix.vcd          #   Waveform simulasi
│   └── *.png                   #   Grafik waveform & pratinjau panel 8x8
├── fpga/                       # Wrapper DE1-SoC, constraints, bitstream & laporan Quartus
│   ├── led_matrix_fpga_top.sv  #   Top wrapper (instansiasi src/led_matrix_core + 7-seg HEX0)
│   ├── tech_clk_gen.sv         #   Isolasi PLL vendor (Altera altpll)
│   ├── input_sync.sv           #   2-FF synchronizer untuk 4 saklar input
│   ├── tb_fpga_wrapper.sv      #   Smoke test wrapper FPGA
│   ├── de1_soc.qsf / .sdc      #   Pin mapping & timing constraint DE1-SoC (50 MHz)
│   ├── build_quartus.tcl       #   Skrip kompilasi Quartus Prime
│   ├── fpga_wrapper_sim.log    #   Log smoke test wrapper (PASS)
│   ├── yosys_synth_report.log  #   Log sintesis generik Yosys (0 latch)
│   └── output_files/           #   Bitstream .sof, .fit.summary, .sta.summary, .sta.rpt, .flow.rpt
├── librelane/                  # Implementasi ASIC RTL-to-GDSII pada Sky130
│   ├── config.json             #   Konfigurasi LibreLane Classic Flow (50 MHz)
│   ├── led_matrix_core_gds.png #   Render layout GDSII
│   ├── final/                  #   led_matrix_core.gds, led_matrix_core.nl.v, metrics.json
│   └── reports/                #   Laporan Yosys, OpenSTA, Magic/KLayout DRC, Netgen LVS, Antenna
└── docs/                       # Dokumentasi spesifikasi & analisis
    ├── W11-Spesifikasi-dan-Arsitektur.md
    └── W13-Analisis-Log-LibreLane-dan-FPGA-vs-ASIC.md
```

## Ringkasan Hasil Verifikasi, FPGA, dan ASIC

| Tahap | Tool | Hasil Utama | Referensi |
|---|---|---|---|
| RTL Lint | Verilator `-Wall` | 0 warnings, 0 errors (core & wrapper) | [`tb/verilator_lint.log`](tb/verilator_lint.log) |
| Simulasi Fungsional | Icarus Verilog 12.0 + Python | 6/6 PASS, 100% FSM coverage (`11111`) | [`tb/sim_pass.log`](tb/sim_pass.log) |
| Wrapper Smoke Test | Icarus Verilog 12.0 | PASS (Reset, PLL Lock, 2-FF Sync, 7-Seg `0→2→4→0`) | [`fpga/fpga_wrapper_sim.log`](fpga/fpga_wrapper_sim.log) |
| Sintesis Generik | Yosys 0.33 | 945 sel, 173 FF, 0 BRAM, 0 latch | [`fpga/yosys_synth_report.log`](fpga/yosys_synth_report.log) |
| Implementasi FPGA | Quartus Prime Lite 25.1std (DE1-SoC) | 0 errors · 156 ALMs (<1%) · 187 FF · 0 BRAM · 1 PLL · $F_{\max} = 199,52\text{ MHz}$ | [`fpga/output_files/led_matrix_de1soc.fit.summary`](fpga/output_files/led_matrix_de1soc.fit.summary) |
| Implementasi ASIC | LibreLane (`sky130A`) | Magic DRC 0 · KLayout DRC 0 · LVS Clean · Antenna 0 · Die $151,81 \times 162,53\ \mu\text{m}$ ($0,0247\text{ mm}^2$) · 1,065 mW | [`docs/W13-Analisis-Log-LibreLane-dan-FPGA-vs-ASIC.md`](docs/W13-Analisis-Log-LibreLane-dan-FPGA-vs-ASIC.md) |

## Perbandingan Singkat: FPGA vs. ASIC

| Metrik | FPGA — DE1-SoC (Cyclone V, 28 nm) | ASIC — Sky130 (`sky130_fd_sc_hd`, 130 nm) |
|---|---|---|
| Resource / Sel | 156 ALMs (<1%) + 187 FF + 1 PLL | 591 sel sintesis (1.150 stdcell final) + 153 FF |
| Luas Silikon | Fabric FPGA siap pakai | $151,81 \times 162,53\ \mu\text{m}$ ($0,0247\text{ mm}^2$), util 59,68% |
| $F_{\max}$ (Target 50 MHz) | 199,52 MHz (Slow 85°C) | 79,72 MHz (Worst SS + 4 ns I/O) / 150,08 MHz (reg-to-reg SS) / 121,24 MHz (TT) |
| Setup / Hold Slack | +14,931 ns / +0,171 ns (TNS = 0) | +7,456 ns / +0,108 ns (TNS = 0) |
| Daya Total | Skala ratusan mW (board FPGA) | 1,065 mW (Typical TT @ 50 MHz, Leakage 11,33 nW) |
| Keluaran | `fpga/output_files/led_matrix_de1soc.sof` | `librelane/final/gds/led_matrix_core.gds` |

## Perintah Reproduksi

```bash
# Lint SystemVerilog
verilator --lint-only -Wall --top-module led_matrix_core \
    src/font_rom.sv src/display_scanner.sv src/led_matrix_core.sv

# Golden Model & Simulasi Self-Checking
python3 tb/golden_model.py
iverilog -g2012 -Wall -o tb/sim_core.out \
    src/font_rom.sv src/display_scanner.sv src/led_matrix_core.sv tb/tb_led_matrix_core.sv
vvp tb/sim_core.out

# Kompilasi FPGA (DE1-SoC / Quartus Prime)
quartus_sh -t fpga/build_quartus.tcl

# RTL-to-GDSII (LibreLane Sky130)
cd librelane && librelane --pdk sky130A config.json
```
