# Analisis Log LibreLane (Sky130) & Perbandingan FPGA vs. ASIC — W13
## LED Matrix 8×8 Running Text Controller (`led_matrix_core`)

> **Mata Kuliah:** ACK3DAB3 — Aplikasi Sistem Digital (S1 Teknik Komputer, Telkom University)  
> **Target ASIC:** LibreLane *Classic Flow* · Open PDK **SkyWater Sky130 (`sky130A`)** · Library **`sky130_fd_sc_hd`** (130 nm CMOS, 1,8 V)  
> **Target Clock:** **50 MHz** ($T_{\text{clk}} = 20,0\text{ ns}$) · **Portable Core:** 3 file `src/*.sv` **100% identik** dengan prototipe FPGA DE1-SoC.

---

## 1. Ringkasan Signoff ASIC (`sky130A`)

| Kriteria Signoff (Slide 6 & 8) | Target | Hasil Aktual | Status | Bukti Log |
|---|---|---|---|---|
| **Portable Core RTL** | 0 ubahan dari FPGA | `src/font_rom.sv`, `display_scanner.sv`, `led_matrix_core.sv` utuh | **PASS** | `librelane/config.json` |
| **Yosys Synthesis Check & Latches** | 0 error, 0 latch | **0 error, 0 latch** (`591` sel awal → `1.150` stdcell final) | **PASS** | `librelane/reports/yosys_stat.rpt` |
| **Setup Timing (9 corner PVT)** | Slack > 0, TNS = 0 | Worst WNS = **`+7,456 ns`** (`max_ss_100C_1v60`), TNS = **`0,000`** | **PASS** | `librelane/reports/sta_postpnr_summary.rpt` |
| **Hold Timing (9 corner PVT)** | Slack > 0, TNS = 0 | Worst WNS = **`+0,108 ns`** (`min_ff_n40C_1v95`), TNS = **`0,000`** | **PASS** | `librelane/reports/sta_postpnr_summary.rpt` |
| **Routing DRC** | 0 violations | **`0`** | **PASS** | `librelane/final/metrics.json` |
| **Magic DRC (`drc(full)`)** | 0 violations | **`0`** (`No errors found.`) | **PASS** | `librelane/reports/magic_drc.rpt` |
| **KLayout DRC** | 0 violations | **`0`** | **PASS** | `librelane/reports/klayout_drc.xml` |
| **Netgen LVS** | Clean match | **`0` error, `0` unmatched pin** (`Circuits match uniquely.`) | **PASS** | `librelane/reports/netgen_lvs.rpt` |
| **Antenna Check** | 0 violations | **`0` pin, `0` net violations** | **PASS** | `librelane/reports/antenna.rpt` |
| **Final GDSII Stream** | Tape-out ready | `librelane/final/gds/led_matrix_core.gds` (`2,06 MB`) | **PASS** | `librelane/led_matrix_core_gds.png` |

---

## 2. Bedah 5 Aspek Analisis Log (Sesuai Checklist Slide 7)

### 2.1 Yosys Synthesis — Statistik Sel & Sumber Area Terbesar
*Sumber:* `librelane/reports/yosys_stat.rpt` & `librelane/final/metrics.json`

| Metrik Sintesis | Nilai | Keterangan |
|---|---:|---|
| **Jumlah Port Core** | **25 pin** (9 port) | 6 input + 19 output (persis spesifikasi W11) |
| **Total Sel Hasil Sintesis (Pre-PnR)** | **591 sel** | Library `sky130_fd_sc_hd`, luas **`7.926,35 µm²`** |
| **Elemen Sekuensial (`dfrtp_2`)** | **153 FF** | Luas **`4.020,11 µm²`** (**`50,72%`** dari total luas logika!) |
| **Elemen Kombinasional** | **438 sel** | Luas **`3.906,25 µm²`** (`49,28%`), terbesar: `a22o_2` (85 sel, `850,82 µm²`), `nor2_2` (34), `and2_2` (28), `and3_2` (26), `or2_2` (19), `a21o_2` (18), `inv_2` (18), `o22a_2` (17) |
| **Sel Standar Aktif Final (Post-PnR)** | **1.150 sel** | Luas **`11.652,4 µm²`** (bertambah buffer CTS, *fanout buffer*, dan *hold delay cell*) |
| **Total Instansiasi Fisik (termasuk fill)** | **3.505 sel** | Termasuk `decap_3`, `tapvpwrvgnd_1`, dan `fill_*` |
| **Latch (`$dlatch`) / BRAM** | **0 / 0** | 100% sinkron & tanpa SRAM/BRAM macro |

**Jawaban Pertanyaan Slide 7 (*Bagian RTL mana yang menghasilkan sel terbanyak?*):**
1. **Register sekuensial (`frame_buf` 64-bit, `char_buf` 40-bit, `scroll_cnt` 24-bit, dan `scan_cnt` 16-bit)** beserta gerbang pemilih/enable-nya (`85` sel `sky130_fd_sc_hd__a22o_2`) mendominasi luas rangkaian — flip-flop `dfrtp_2` saja menyumbang **50,72% (`4.020,11 µm²`)** dari total luas sintesis.
2. Jumlah flip-flop pasca-mapping Yosys turun dari 173 FF mentah menjadi **153 FF** karena optimasi konstanta oleh Yosys (bit baris ke-7 pada pola font 5×8 selalu bernilai `0`, sehingga flip-flop konstan di `char_buf` dan `frame_buf` otomatis dipangkas untuk menghemat area dan daya).

---

### 2.2 OpenSTA (Pre-PnR vs. Post-PnR) — Slack, $F_{\max}$, dan Jejak *Critical Path*
*Sumber:* `librelane/reports/sta_prepnr_summary.rpt`, `sta_postpnr_summary.rpt`, `sta_postpnr_max_ss.rpt`

| Tahap & Corner PVT | Setup WNS (ns) | Setup Reg-to-Reg (ns) | Hold WNS (ns) | TNS (ns) | Estimasi $F_{\max}$ |
|---|---:|---:|---:|---:|---:|
| **Pre-PnR Overall** (`nom_ss_100C_1v60`) | `+9,346` | `+14,778` | `+0,045` | `0,000` | 93,86 MHz |
| **Post-PnR Typical** (`nom_tt_025C_1v80`) | **`+11,752`** | **`+16,511`** | `+0,320` | `0,000` | **121,24 MHz** *(286,6 MHz reg-to-reg)* |
| **Post-PnR Worst Setup** (`max_ss_100C_1v60`) | **`+7,456`** | **`+13,337`** | `+0,919` | `0,000` | **79,72 MHz** *(150,08 MHz reg-to-reg)* |
| **Post-PnR Worst Hold** (`min_ff_n40C_1v95`) | `+13,207` | `+17,710` | **`+0,108`** | `0,000` | — |

* **Clock Tree Synthesis (CTS):** 3 tingkat buffer (`clkbuf_16` → `clkbuf_8` → `clkbuf_16`) menghasilkan *worst clock skew* sebesar **`0,314 ns`** (setup) dan **`-0,455 ns`** (hold).
* **Perbaikan Hold Post-PnR:** Hold slack membaik dari `+0,045 ns` (pre-PnR) menjadi **`+0,108 ns`** (post-PnR) setelah OpenROAD menyisipkan *delay gate* (`sky130_fd_sc_hd__dlygate4sd3_1`) pada jalur pendek.

**Jawaban Pertanyaan Slide 7 (*Sel dan net apa yang membentuk critical path?*):**
1. **Critical Path Keseluruhan (Input-to-Reg, Slack `+7,456 ns` @ `max_ss_100C_1v60`):**
   - **Startpoint:** Port input `speed_sel` *(dengan beban input eksternal `4,000 ns`)*
   - **Rantai Sel Standar Sky130:**
     `speed_sel` → `input5` (`clkdlybuf4s25_1`, `0,611 ns`) → `fanout66` (`clkdlybuf4s25_1`, `1,001 ns`, fanout 10) → `_0586_` (`mux2_1`, `0,887 ns` — pemilih `SCROLL_DIV_FAST` vs `SCROLL_DIV_SLOW`) → `_0588_` (`or4_2`, `1,539 ns`) → `_0589_` (`a2111o_2`, `0,790 ns`) → `_0590_` (`a211o_2`, `0,641 ns`) → `_0789_` (`a21o_2`, `0,485 ns` — komparator 24-bit `scroll_cnt >= scroll_limit - 1`) → `fanout25` (`clkdlybuf4s25_1`, `1,077 ns`, fanout 10) → `_0861_` (`or4b_2`, `1,889 ns`) → `_0862_` (`o21ai_2`, `0,157 ns`)
   - **Endpoint:** `_1021_/D` (`sky130_fd_sc_hd__dfrtp_2`) · Arrival `13,107 ns` vs Required `20,563 ns` → **MET (`+7,456 ns`)**.
2. **Critical Path Internal Register-to-Register (Slack `+13,337 ns` → `150,08 MHz` @ `max_ss_100C_1v60`):**
   - **Startpoint → Endpoint:** `u_display_scanner.scan_cnt[0]` (`_0882_`, `dfrtp_2`) → rantai *carry* counter 16-bit (`and4_2` → `and4_2` → `and4_2` → `and3_2` → `and3_2` → `a21o_2` → `dlygate4sd3_1` → `and2_2`) → `_0897_/D` (`dfrtp_2`).

---

### 2.3 OpenROAD Floorplan & Placement — Dimensi Die/Core & Faktor Penentu Luas
*Sumber:* `librelane/final/metrics.json` & `librelane/led_matrix_core_gds.png`

| Parameter Fisik | Nilai |
|---|---|
| **Ukuran Die (`design__die__bbox`)** | **`151,81 µm × 162,53 µm`** = **`24.673,7 µm²`** (**`0,0247 mm²`**) |
| **Ukuran Core (`design__core__bbox`)** | **`140,76 µm × 138,72 µm`** = **`19.526,2 µm²`** (**`0,0195 mm²`**) |
| **Luas Sel Standar Aktif Final** | **`11.652,4 µm²`** |
| **Utilisasi Sel Standar Final** | **`59,68%`** *(target floorplan awal `FP_CORE_UTIL = 40%`, naik setelah CTS + buffer)* |
| **Jumlah Pin Total** | **27 pin** (`25` pin sinyal + `VPWR` + `VGND`) pada keliling die `628,68 µm` (~23,3 µm/pin) |

**Jawaban Pertanyaan Slide 7 (*Apakah luas ditentukan oleh logika, I/O, atau routing?*):**
Luas chip bersifat ***core-limited* (ditentukan oleh kebutuhan area logika sel standar + buffer CTS/hold)**, **bukan *I/O-limited*** (karena pin I/O dijaga ramping hanya 25 pin sinyal sesuai desain W11 sehingga jarak antar pin sangat lega ~23 µm) dan **bukan *routing-limited*** (seluruh 20,51 mm kabel selesai di-route tanpa kongesti dan 0 DRC).

---

### 2.4 OpenROAD / OpenSTA Power — Distribusi Daya
*Sumber:* `librelane/reports/sta_postpnr_power.rpt` (`nom_tt_025C_1v80`, 50 MHz, 1,8 V)

| Kelompok Rangkaian | Internal (mW) | Switching (mW) | Leakage (nW) | Total (mW) | Porsi (%) |
|---|---:|---:|---:|---:|---:|
| **Clock Network (CTS)** | 0,3673 | 0,1475 | 6,62 | **0,5149** | **48,3%** |
| **Sequential (153 FF)** | 0,3420 | 0,0181 | 1,82 | **0,3602** | **33,8%** |
| **Combinational Logic** | 0,1064 | 0,0840 | 2,89 | **0,1904** | **17,9%** |
| **Total (`nom_tt_025C_1v80`)** | **0,8158 (76,6%)** | **0,2496 (23,4%)** | **11,33 (0,001%)** | **1,0654 mW** | **100,0%** |

*(Pada kondisi worst-case `metrics.json`, daya total puncak adalah **`1,247 mW`** dengan internal `0,939 mW`, switching `0,308 mW`, dan leakage `22,25 nW`.)*

**Jawaban Pertanyaan Slide 7 (*Blok mana yang mendominasi daya dan mengapa?*):**
**Jaringan clock (*Clock Tree*, `48,3%`) dan register sekuensial (`33,8%`) — gabungan keduanya `82,1%` dari total daya!** Mengacu pada $P_{\text{dyn}} = \alpha C V^2 f$, sinyal clock selalu aktif berdenyut pada setiap siklus 50 MHz ($\alpha = 1$) menggerakkan 3 tingkat `clkbuf` dan 153 input clock flip-flop, sementara gerbang kombinasional hanya berpindah saat counter/scroll berubah (`17,9%`). Daya statis (*leakage*) sangat kecil (`11,33 nW`) karena teknologi Sky130 memiliki gerbang 130 nm yang tahan kebocoran arus.

---

### 2.5 Routing & Physical Signoff
*Sumber:* `librelane/final/metrics.json`, `magic_drc.rpt`, `klayout_drc.xml`, `netgen_lvs.rpt`, `antenna.rpt`

* **Total Wirelength:** **`20.511 µm`** (`20,51 mm`) · **Total Vias:** **`6.180 vias`**
* **Routing DRC / Magic DRC / KLayout DRC:** **`0` / `0` / `0`**
* **Netgen LVS:** **`0` errors, `0` unmatched pins** (`Circuits match uniquely.`)
* **Antenna Check:** **`0` pin violations, `0` net violations** (dibantu `GRT_REPAIR_ANTENNAS: true`)

**Jawaban Pertanyaan Slide 7 (*Apakah layout bersih? Dari mana pelanggaran berasal?*):**
Layout **100% bersih (*tape-out clean*) pada percobaan pertama** tanpa satu pun pelanggaran DRC, LVS, maupun antena. Penyesuaian pitch power grid (`PDN_VPITCH = PDN_HPITCH = 40 µm`) dan pemakaian utilisasi awal yang lega (`FP_CORE_UTIL = 40%`) berhasil mencegah kongesti routing dan kesalahan pemasangan *power strap* pada die berukuran kecil.

---

## 3. Tabel Perbandingan Resmi: FPGA (DE1-SoC) vs. ASIC (Sky130) (Slide 11 & 52)

| Dimensi Perbandingan | FPGA — Intel Altera DE1-SoC (`5CSEMA5F31C6`) | ASIC — SkyWater Sky130 (`led_matrix_core.gds`) | Analisis Trade-Off |
|---|---|---|---|
| **Kode Inti RTL (`src/`)** | 3 file `.sv` utuh (+ wrapper `fpga/`) | 3 file `.sv` **100% sama tanpa ubahan** | Membuktikan portabilitas RTL bebas vendor IP. |
| **Teknologi Proses** | 28 nm (Cyclone V pre-fabricated FPGA) | 130 nm CMOS (`sky130_fd_sc_hd`, 1,8 V) | FPGA memakai node lebih kecil, namun ada overhead routing SRAM terprogram. |
| **Sumber Daya Logika** | **156 ALMs** (<1% dari 32.070) + **187 FF** + **1 PLL** *(0 BRAM, 0 DSP)* | **591 sel sintesis** (**1.150 stdcell final** termasuk buffer CTS/hold) + **153 FF** *(0 macro)* | Yosys memangkas 20 FF bit konstan; FPGA menambah 8 FF `input_sync` & wrapper. |
| **Luas Silikon** | Memakai seluruh die FPGA Cyclone V siap pakai | **`151,81 × 162,53 µm` = `0,0247 mm²`** (Core `0,0195 mm²`, util `59,68%`) | ASIC hanya mencetak silikon seukuran yang dibutuhkan (~0,025 mm²). |
| **Target Clock / $F_{\max}$** | Target 50 MHz · **$F_{\max} = 199,52\text{ MHz}$** (Slow 85°C) / `197,28 MHz` (0°C) | Target 50 MHz · **$F_{\max} = 79,72\text{ MHz}$** (Worst SS + 4 ns I/O delay) · **`150,08 MHz`** *(reg-to-reg SS)* · **`121,24 MHz`** *(Typical TT)* | Keduanya jauh melampaui target 50 MHz. FPGA 28 nm lebih cepat pada *carry chain* terdedikasi; pada ASIC 130 nm jalur `speed_sel` terkena beban input 4 ns + buffer fanout. |
| **Setup / Hold Slack** | Setup **`+14,931 ns`** · Hold **`+0,171 ns`** (TNS = `0`) | Setup **`+7,456 ns`** · Hold **`+0,108 ns`** (TNS = `0`) | Keduanya 100% *timing clean* di seluruh corner PVT. |
| **Estimasi Daya** | Skala ratusan mW (chip FPGA + PLL + SRAM konfigurasi) | **`1,065 mW`** (Typical TT, 50 MHz) · **`1,247 mW`** (Worst) | ASIC jauh lebih hemat daya (>100× lebih irit dari papan FPGA), cocok untuk prioritas PPA **Area & Power**. |
| **Waktu Implementasi & Biaya** | **2 menit** compile (`.sof`), $0 biaya mask | **~6 menit** EDA run (`.gds`), butuh biaya mask & 3–6 bulan fabrikasi | FPGA unggul untuk prototipe cepat; ASIC unggul mutlak pada area mikro & daya 1 mW untuk produksi massal. |
| **Artefak Keluaran** | `fpga/output_files/led_matrix_de1soc.sof` | `librelane/final/gds/led_matrix_core.gds` | Siap program JTAG (FPGA) vs. siap kirim ke *foundry* (ASIC). |
