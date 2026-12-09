# LED Matrix 8×8 Running Text Controller

**Tugas Besar — ACK3DAB3 Aplikasi Sistem Digital**  
S1 Teknik Komputer, Telkom University  
**Tema 07 — Human-Machine Interface (HMI)**

---

## Ringkasan Desain

Kontroler **LED Matrix 8×8 Running Text** berbasis SystemVerilog portabel (*vendor-free*) yang dikompilasi tanpa perubahan kode inti (`src/`) untuk dua target implementasi:
1. **FPGA Prototyping (W12):** Intel Altera DE1-SoC (Cyclone V `5CSEMA5F31C6`) / AMD Xilinx Basys-3 (Artix-7 `XC7A35T`).
2. **ASIC RTL-to-GDSII (W13):** LibreLane pada Open PDK **Sky130 (`sky130A`)**.

### Spesifikasi Inti
| Parameter | Nilai |
|---|---|
| **Top Module Core** | `led_matrix_core` (`src/led_matrix_core.sv`) |
| **Target Clock** | **50 MHz** ($T_{\text{clk}} = 20\text{ ns}$) |
| **Antarmuka Core** | **25 pin** (6 input: `clk, rst_n, en, pause, msg_sel, speed_sel`; 19 output: `row_out[7:0], col_out[7:0], fsm_state[2:0]`) |
| **Control Path** | FSM 5 state (`typedef enum logic [2:0]`): `IDLE`, `LOAD_CHAR`, `WAIT_SCROLL`, `SHIFT_COL`, `PAUSED` |
| **Fitur Utama** | 2 pesan preset (`"TELKOM  "`, `"ASD 26  "`), 2 kecepatan scroll (200 ms / 100 ms), *enable/idle*, *pause/resume* dengan multiplexing 8 kolom kontinu |
| **Prioritas PPA** | **Area & Power** (tanpa SRAM/BRAM macro) |
| **Target PDK** | **Sky130 (`sky130A`)** |

---

## Struktur Repositori

```text
.
├── src/                        # Portable core RTL (SystemVerilog murni, bebas vendor IP)
│   ├── font_rom.sv             #   LUT kombinasional 12 karakter (5x8)
│   ├── display_scanner.sv      #   Multiplexer 8 kolom kontinu (output registered)
│   └── led_matrix_core.sv      #   Top core: FSM 5 state, timer, frame_buf 64-bit
├── tb/                         # Verifikasi fungsional & waveform (W12)
│   ├── golden_model.py         #   Model referensi Python cycle-accurate
│   ├── tb_led_matrix_core.sv   #   Self-checking testbench (5 skenario, 100% FSM coverage)
│   ├── plot_vcd.py             #   Visualisasi waveform .vcd ke PNG
│   ├── expected_frames.hex     #   3 frame 64-bit acuan dari Golden Model
│   ├── ascii_preview.txt       #   Pratinjau 8x8 ASCII dari Golden Model
│   ├── verilator_lint.log      #   Log Verilator -Wall (0 warnings, 0 errors)
│   ├── sim_pass.log            #   Log hasil uji otomatis (6/6 PASS, state_hit=11111)
│   ├── led_matrix.vcd          #   Rekaman waveform simulasi
│   └── *.png                   #   Grafik waveform & panel visual 8x8
├── fpga/                       # Wrapper vendor, constraints & laporan FPGA (W12)
│   ├── led_matrix_fpga_top.sv  #   Top wrapper (instansiasi src/led_matrix_core utuh)
│   ├── tech_clk_gen.sv         #   Isolasi PLL/MMCM (Altera altpll / Xilinx MMCME2)
│   ├── input_sync.sv           #   2-FF synchronizer untuk 4 saklar input
│   ├── tb_fpga_wrapper.sv      #   Smoke test wrapper FPGA
│   ├── de1_soc.qsf / .sdc      #   Pin mapping & timing constraint Intel DE1-SoC
│   ├── build_quartus.tcl       #   Skrip kompilasi Quartus Prime
│   ├── basys3.xdc              #   Pin mapping & timing constraint AMD Basys-3
│   ├── build_vivado.tcl        #   Skrip kompilasi Vivado
│   ├── fpga_wrapper_sim.log    #   Log smoke test wrapper (PASS)
│   └── yosys_synth_report.log  #   Log sintesis generik Yosys (945 sel, 173 FF, 0 latch)
├── librelane/                  # Konfigurasi RTL-to-GDSII Sky130 (W13)
│   └── config.json
└── docs/                       # Dokumentasi spesifikasi & laporan
    └── W11-Spesifikasi-dan-Arsitektur.md
```

---

## Ringkasan Hasil Verifikasi (W12)

| Pengujian | Tool | Hasil | Bukti Log |
|---|---|---|---|
| **Lint Core & Wrapper** | Verilator `-Wall` | **PASS** (0 warnings, 0 errors) | [`tb/verilator_lint.log`](tb/verilator_lint.log) |
| **Functional Self-Checking TB** | Icarus Verilog 12.0 + Python Golden Model | **PASS** (6/6 checks, 100% FSM coverage `11111`) | [`tb/sim_pass.log`](tb/sim_pass.log) |
| **FPGA Wrapper Smoke Test** | Icarus Verilog 12.0 | **PASS** (Reset, PLL Lock, 2-FF Sync, 7-Seg `0→2→4→0`) | [`fpga/fpga_wrapper_sim.log`](fpga/fpga_wrapper_sim.log) |
| **Generic Synthesis & Latch Check** | Yosys 0.33 | **PASS** (945 sel, 173 FF, 0 BRAM, **0 latch**) | [`fpga/yosys_synth_report.log`](fpga/yosys_synth_report.log) |
| **FPGA Compilation (DE1-SoC)** | Quartus Prime Lite 25.1std (Cyclone V `5CSEMA5F31C6`) | **PASS** (0 errors · **156 ALMs (<1%)** · **187 Registers** · **0 BRAM** · **1 PLL** · **$F_{\max} = 199.52\text{ MHz}$** @ Slow 85°C / **$197.28\text{ MHz}$** @ Slow 0°C · Setup Slack $+14.931\text{ ns}$ · Hold Slack $+0.171\text{ ns}$) | [`fpga/output_files/led_matrix_de1soc.fit.summary`](fpga/output_files/led_matrix_de1soc.fit.summary), [`led_matrix_de1soc.sta.summary`](fpga/output_files/led_matrix_de1soc.sta.summary), [`led_matrix_de1soc.sof`](fpga/output_files/led_matrix_de1soc.sof) |

---

## Perintah Reproduksi

```bash
# 1. Lint SystemVerilog
verilator --lint-only -Wall --top-module led_matrix_core \
    src/font_rom.sv src/display_scanner.sv src/led_matrix_core.sv

# 2. Golden Model + Self-Checking Simulation
python3 tb/golden_model.py
iverilog -g2012 -Wall -o tb/sim_core.out \
    src/font_rom.sv src/display_scanner.sv src/led_matrix_core.sv tb/tb_led_matrix_core.sv
vvp tb/sim_core.out

# 3. Kompilasi FPGA (Intel DE1-SoC / Quartus Prime)
quartus_sh -t fpga/build_quartus.tcl
```
