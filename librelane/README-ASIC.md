# ASIC RTL-to-GDSII Flow — SkyWater Sky130 (`librelane/`)

Implementasi ASIC *standard-cell* untuk modul *portable core* **`led_matrix_core`** (`src/font_rom.sv`, `src/display_scanner.sv`, `src/led_matrix_core.sv`) tanpa perubahan RTL dari prototipe FPGA.

## Konfigurasi & Hasil Signoff (`sky130A`, 50 MHz / 20 ns)

* **Konfigurasi:** [`config.json`](config.json) (`FP_CORE_UTIL=40`, `PL_TARGET_DENSITY_PCT=55`, `PDN_VPITCH/HPITCH=40.0`, `GRT_REPAIR_ANTENNAS=true`)
* **GDSII Final:** [`final/gds/led_matrix_core.gds`](final/gds/led_matrix_core.gds) · Visual layout: [`led_matrix_core_gds.png`](led_matrix_core_gds.png)
* **Netlist Post-Route:** [`final/nl/led_matrix_core.nl.v`](final/nl/led_matrix_core.nl.v)
* **Metrik Lengkap:** [`final/metrics.json`](final/metrics.json) & [`W13_metrics_summary.txt`](W13_metrics_summary.txt)

| Metrik Utama | Hasil (`sky130A` / `sky130_fd_sc_hd`) |
|---|---|
| **Synthesized / Final Stdcells** | `591` sel awal (`7.926,35 µm²`) → `1.150` stdcell aktif (`11.652,4 µm²`), `153` FF, **0 latch** |
| **Die / Core Dimensions** | Die `151,81 × 162,53 µm` (`0,0247 mm²`) · Core `140,76 × 138,72 µm` (`0,0195 mm²`) · Util `59,68%` |
| **Post-Route Timing (50 MHz)** | Worst Setup WNS = **`+7,456 ns`** (`Fmax = 79,72 MHz` overall / `150,08 MHz` reg-to-reg) · Typical `121,24 MHz` · Hold WNS = **`+0,108 ns`** · TNS = `0` |
| **Total Power (`nom_tt_025C_1v80`)** | **`1,065 mW`** (Clock `48,3%`, Sequential `33,8%`, Combinational `17,9%`; Leakage `11,33 nW`) |
| **Wirelength / Vias** | `20.511 µm` / `6.180 vias` |
| **Physical Signoff** | **Magic DRC: `0`** · **KLayout DRC: `0`** · **Netgen LVS: `0` (Clean Match)** · **Antenna: `0`** |

Analisis log lengkap dan tabel perbandingan FPGA vs. ASIC tersedia di [`../docs/W13-Analisis-Log-LibreLane-dan-FPGA-vs-ASIC.md`](../docs/W13-Analisis-Log-LibreLane-dan-FPGA-vs-ASIC.md).
