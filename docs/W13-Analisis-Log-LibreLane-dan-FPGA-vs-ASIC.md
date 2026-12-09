# Analisis Log LibreLane (Sky130) & Perbandingan FPGA vs. ASIC
## LED Matrix 8×8 Running Text Controller (`led_matrix_core`)

**Target ASIC:** LibreLane *Classic Flow* · Open PDK SkyWater Sky130 (`sky130A`, `sky130_fd_sc_hd`, 130 nm CMOS, 1,8 V)  
**Target Clock:** 50 MHz ($T_{\text{clk}} = 20,0\text{ ns}$) · **Sumber RTL:** `src/font_rom.sv`, `src/display_scanner.sv`, `src/led_matrix_core.sv` (identik dengan target FPGA DE1-SoC).

---

## 1. Ringkasan Signoff ASIC (`sky130A`)

| Kriteria | Target | Hasil Aktual | Status | Sumber |
|---|---|---|---|---|
| Portable Core RTL | Tanpa ubahan dari FPGA | 3 file `src/*.sv` utuh | PASS | `librelane/config.json` |
| Sintesis Yosys & Latch | 0 error, 0 latch | 0 error, 0 latch (591 sel awal → 1.150 stdcell final) | PASS | `librelane/reports/yosys_stat.rpt` |
| Setup Timing (9 corner) | Slack > 0, TNS = 0 | Worst WNS = +7,456 ns (`max_ss_100C_1v60`), TNS = 0 | PASS | `librelane/reports/sta_postpnr_summary.rpt` |
| Hold Timing (9 corner) | Slack > 0, TNS = 0 | Worst WNS = +0,108 ns (`min_ff_n40C_1v95`), TNS = 0 | PASS | `librelane/reports/sta_postpnr_summary.rpt` |
| Routing DRC | 0 violations | 0 | PASS | `librelane/final/metrics.json` |
| Magic DRC (`drc(full)`) | 0 violations | 0 (`No errors found.`) | PASS | `librelane/reports/magic_drc.rpt` |
| KLayout DRC | 0 violations | 0 | PASS | `librelane/reports/klayout_drc.log` |
| Netgen LVS | Clean match | 0 error, 0 unmatched pin (`Circuits match uniquely.`) | PASS | `librelane/reports/netgen_lvs.rpt` |
| Antenna Check | 0 violations | 0 pin, 0 net violations | PASS | `librelane/reports/antenna.rpt` |
| GDSII Final | Tape-out ready | `librelane/final/gds/led_matrix_core.gds` (2,06 MB) | PASS | `librelane/led_matrix_core_gds.png` |

---

## 2. Analisis Log Tahap demi Tahap

### 2.1 Sintesis Yosys — Statistik Sel & Dominasi Area
*Referensi: `librelane/reports/yosys_stat.rpt`, `librelane/final/metrics.json`*

| Metrik Sintesis | Nilai | Keterangan |
|---|---:|---|
| Jumlah Port Core | 25 pin (9 port) | 6 input + 19 output |
| Total Sel Sintesis (Pre-PnR) | 591 sel | Library `sky130_fd_sc_hd`, luas 7.926,35 µm² |
| Elemen Sekuensial (`dfrtp_2`) | 153 FF | Luas 4.020,11 µm² (50,72% dari luas logika sintesis) |
| Elemen Kombinasional | 438 sel | Luas 3.906,25 µm² (49,28%); terbesar: `a22o_2` (85 sel, 850,82 µm²), `nor2_2` (34), `and2_2` (28), `and3_2` (26), `or2_2` (19), `a21o_2` (18), `inv_2` (18), `o22a_2` (17) |
| Sel Standar Aktif Final (Post-PnR) | 1.150 sel | Luas 11.652,4 µm² (bertambah buffer CTS, fanout buffer, dan delay gate perbaikan hold) |
| Total Instansiasi Fisik | 3.505 sel | Termasuk `decap_3`, `tapvpwrvgnd_1`, dan `fill_*` |
| Latch / BRAM | 0 / 0 | Seluruh desain sinkron tanpa macro memori |

**Analisis:** Bagian RTL yang menyumbang sel dan area terbesar adalah blok register sekuensial (`frame_buf` 64-bit, `char_buf` 40-bit, `scroll_cnt` 24-bit, dan `scan_cnt` 16-bit) beserta gerbang pemilihan/enable (`85` sel `sky130_fd_sc_hd__a22o_2`). Elemen flip-flop `dfrtp_2` saja mengambil 50,72% luas hasil sintesis. Yosys juga memangkas 20 FF dari 173 FF mentah menjadi 153 FF karena bit baris ke-7 pada pola font 5×8 selalu konstan bernilai `0`, sehingga otomatis dioptimasi keluar.

---

### 2.2 Analisis Timing OpenSTA (Pre-PnR vs. Post-PnR) & *Critical Path*
*Referensi: `librelane/reports/sta_prepnr_summary.rpt`, `sta_postpnr_summary.rpt`, `sta_postpnr_max_ss.rpt`*

| Tahap & Corner PVT | Setup WNS (ns) | Setup Reg-to-Reg (ns) | Hold WNS (ns) | TNS (ns) | Estimasi $F_{\max}$ |
|---|---:|---:|---:|---:|---:|
| Pre-PnR Overall (`nom_ss_100C_1v60`) | +9,346 | +14,778 | +0,045 | 0,000 | 93,86 MHz |
| Post-PnR Typical (`nom_tt_025C_1v80`) | +11,752 | +16,511 | +0,320 | 0,000 | 121,24 MHz (286,6 MHz reg-to-reg) |
| Post-PnR Worst Setup (`max_ss_100C_1v60`) | +7,456 | +13,337 | +0,919 | 0,000 | 79,72 MHz (150,08 MHz reg-to-reg) |
| Post-PnR Worst Hold (`min_ff_n40C_1v95`) | +13,207 | +17,710 | +0,108 | 0,000 | — |

Clock Tree Synthesis (CTS) membangun pohon clock 3 tingkat (`clkbuf_16` → `clkbuf_8` → `clkbuf_16`) dengan *worst clock skew* sebesar 0,314 ns (setup) dan -0,455 ns (hold). Margin hold meningkat dari +0,045 ns (pre-PnR) menjadi +0,108 ns (post-PnR) setelah OpenROAD menyisipkan *delay gate* (`sky130_fd_sc_hd__dlygate4sd3_1`).

**Jejak *Critical Path* pada Sel Standar Sky130 (`max_ss_100C_1v60`):**
1. **Jalur Terkritis Keseluruhan (Input-to-Reg, Slack `+7,456 ns`):**
   Berawal dari port input `speed_sel` (termasuk beban *external input delay* 4,000 ns) melewati buffer `input5` dan `fanout66` (`clkdlybuf4s25_1`, fanout 10), masuk ke pemilih batas timer `_0586_` (`mux2_1`), berlanjut ke rantai komparator 24-bit `scroll_cnt >= scroll_limit - 1` (`_0588_` `or4_2` → `_0589_` `a2111o_2` → `_0590_` `a211o_2` → `_0789_` `a21o_2` → `fanout25` `clkdlybuf4s25_1` → `_0861_` `or4b_2` → `_0862_` `o21ai_2`), dan berakhir di pin `D` flip-flop `_1021_` (`dfrtp_2`). Total *data arrival* 13,107 ns terhadap *data required* 20,563 ns (MET).
2. **Jalur Terkritis Internal Register-to-Register (Slack `+13,337 ns`, $F_{\max} = 150,08\text{ MHz}$):**
   Berawal dari flip-flop LSB counter pemindai `u_display_scanner.scan_cnt[0]` (`_0882_`, `dfrtp_2`) melewati rantai *carry* 16-bit (`and4_2` → `and4_2` → `and4_2` → `and3_2` → `and3_2` → `a21o_2` → `dlygate4sd3_1` → `and2_2`) menuju flip-flop `_0897_` (`dfrtp_2`).

---

### 2.3 Floorplan & Placement (OpenROAD)
*Referensi: `librelane/final/metrics.json`, `librelane/led_matrix_core_gds.png`*

| Parameter | Nilai |
|---|---|
| Dimensi Die | 151,81 µm × 162,53 µm (24.673,7 µm² / 0,0247 mm²) |
| Dimensi Core | 140,76 µm × 138,72 µm (19.526,2 µm² / 0,0195 mm²) |
| Luas Sel Standar Aktif | 11.652,4 µm² |
| Utilisasi Sel Standar Final | 59,68% (dari target awal `FP_CORE_UTIL = 40%`) |
| Jumlah Pin Total | 27 pin (25 sinyal + `VPWR` + `VGND`) pada keliling 628,68 µm (~23,3 µm/pin) |

**Analisis:** Ukuran chip bersifat *core-limited* (ditentukan oleh luas sel logika dan buffer CTS/hold), bukan *I/O-limited* karena jumlah pin I/O dijaga ramping hanya 25 pin sinyal sehingga jarak antar pin longgar, dan bukan *routing-limited* karena routing selesai bersih tanpa kongesti.

---

### 2.4 Analisis Daya (OpenSTA / OpenROAD)
*Referensi: `librelane/reports/sta_postpnr_power.rpt` (`nom_tt_025C_1v80`, 50 MHz, 1,8 V)*

| Kelompok | Internal (mW) | Switching (mW) | Leakage (nW) | Total (mW) | Porsi |
|---|---:|---:|---:|---:|---:|
| Clock Network (CTS) | 0,3673 | 0,1475 | 6,62 | 0,5149 | 48,3% |
| Sequential (153 FF) | 0,3420 | 0,0181 | 1,82 | 0,3602 | 33,8% |
| Combinational | 0,1064 | 0,0840 | 2,89 | 0,1904 | 17,9% |
| **Total (`nom_tt_025C_1v80`)** | **0,8158 (76,6%)** | **0,2496 (23,4%)** | **11,33 (0,001%)** | **1,0654 mW** | **100,0%** |

*(Pada kondisi worst-case di `metrics.json`, daya puncak tercatat 1,247 mW dengan leakage 22,25 nW.)*

**Analisis:** Jaringan clock (48,3%) dan register sekuensial (33,8%) menyumbang 82,1% total daya. Sesuai persamaan daya dinamis $P = \alpha C V^2 f$, jalur clock berdenyut terus pada 50 MHz ($\alpha = 1$) menggerakkan 3 tingkat buffer clock dan 153 input clock flip-flop, sedangkan gerbang kombinasional hanya berpindah saat counter atau state berubah (17,9%). Daya *leakage* sangat kecil (11,33 nW) karena gerbang 130 nm memiliki arus bocor statis rendah.

---

### 2.5 Routing & Signoff Fisik
*Referensi: `librelane/final/metrics.json`, `magic_drc.rpt`, `klayout_drc.log`, `netgen_lvs.rpt`, `antenna.rpt`*

* **Wirelength & Vias:** Total panjang kawat 20.511 µm (20,51 mm) dengan 6.180 via.
* **DRC, LVS, Antenna:** Routing DRC = 0, Magic DRC = 0, KLayout DRC = 0, Netgen LVS = 0 (`Circuits match uniquely.`), dan Antenna = 0 pin / 0 net violation.
* **Catatan Fisik:** Skala *power distribution network* (`PDN_VPITCH = PDN_HPITCH = 40 µm`) dan utilisasi awal 40% memastikan *power strap* Metal 4/5 terpasang utuh di area core ~140 µm tanpa pelanggaran DRC atau antena.

---

## 3. Perbandingan FPGA (DE1-SoC) vs. ASIC (Sky130)

| Dimensi | FPGA — DE1-SoC (`5CSEMA5F31C6`) | ASIC — Sky130 (`led_matrix_core.gds`) | Analisis Trade-Off |
|---|---|---|---|
| Kode Inti (`src/`) | 3 file `.sv` utuh (+ wrapper `fpga/`) | 3 file `.sv` identik tanpa ubahan | Portabilitas RTL tercapai lintas target. |
| Node Proses | 28 nm (Cyclone V) | 130 nm CMOS (`sky130_fd_sc_hd`, 1,8 V) | FPGA memakai node lebih halus namun membawa overhead routing SRAM. |
| Resource / Sel | 156 ALMs (<1%) + 187 FF + 1 PLL (0 BRAM, 0 DSP) | 591 sel sintesis (1.150 stdcell final) + 153 FF (0 macro) | Yosys memangkas 20 FF konstan; FPGA menambah 8 FF `input_sync` & wrapper. |
| Luas Silikon | Menggunakan die FPGA siap pakai | 151,81 × 162,53 µm (0,0247 mm²), util 59,68% | ASIC sangat ringkas sesuai prioritas area. |
| $F_{\max}$ (Target 50 MHz) | 199,52 MHz (Slow 85°C) / 197,28 MHz (0°C) | 79,72 MHz (SS + 4 ns I/O) · 150,08 MHz (reg-to-reg SS) · 121,24 MHz (TT) | Keduanya aman jauh di atas 50 MHz; *dedicated carry chain* 28 nm membuat FPGA lebih tinggi, sementara ASIC 130 nm dibatasi jalur input `speed_sel` + beban 4 ns. |
| Setup / Hold Slack | +14,931 ns / +0,171 ns (TNS = 0) | +7,456 ns / +0,108 ns (TNS = 0) | Keduanya bersih dari pelanggaran timing di seluruh corner. |
| Daya | Skala ratusan mW (chip FPGA + PLL + SRAM) | 1,065 mW (Typical TT @ 50 MHz) | ASIC >100× lebih hemat daya, cocok untuk target PPA Area & Power. |
| Waktu & Biaya | ~2 menit compile (`.sof`), $0 mask | ~6 menit EDA run (`.gds`), biaya mask + 3–6 bulan fabrikasi | FPGA unggul untuk prototipe cepat; ASIC unggul untuk produksi massal hemat area/daya. |
| Artefak Akhir | `fpga/output_files/led_matrix_de1soc.sof` | `librelane/final/gds/led_matrix_core.gds` | Bitstream konfigurasi vs. masker poligon foundry. |
