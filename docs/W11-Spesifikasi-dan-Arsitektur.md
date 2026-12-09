# Spesifikasi & Arsitektur Sistem
## LED Matrix 8×8 Running Text Controller

**Mata Kuliah:** ACK3DAB3 — Aplikasi Sistem Digital (S1 Teknik Komputer, Telkom University)  
**Tema:** 07 — Human-Machine Interface (HMI)

---

## 1. Latar Belakang & Masalah Nyata
Papan teks berjalan berbasis LED Matrix banyak dipakai pada penunjuk status ruangan, nomor antrean, dan papan informasi digital. Sistem ini membutuhkan kontroler digital yang mampu menggeser karakter secara mulus, melakukan *display refresh* (multiplexing 8 kolom) terus-menerus tanpa kedip, dan merespons kontrol pengguna (*enable*, *pause*, ganti pesan, kecepatan) secara *real-time* dengan ukuran rangkaian yang ringkas serta hemat daya.

---

## 2. Spesifikasi IC

### 2.1 Kebutuhan Fungsional
1. **Teks Berjalan 8×8:** Menggeser teks dari kanan ke kiri pada matriks 8 kolom × 8 baris dengan jarak 1 kolom kosong antar karakter.
2. **2 Pesan Preset (`msg_sel`):**
   - `msg_sel = 0`: `"TELKOM  "` (8 karakter)
   - `msg_sel = 1`: `"ASD 26  "` (8 karakter)
3. **2 Pilihan Kecepatan Scroll (`speed_sel`):**
   - `speed_sel = 0`: Lambat (200 ms/kolom pada 50 MHz)
   - `speed_sel = 1`: Cepat (100 ms/kolom pada 50 MHz)
   - Nilai *divider* dibuat memakai `parameter` agar mudah diperkecil saat simulasi.
4. **Kontrol Alur Pengguna (`en`, `pause`):**
   - `en = 0`: Mesin diam di `IDLE`, layar mati (`0x00`).
   - `en = 1, pause = 0`: Teks berjalan normal.
   - `en = 1, pause = 1`: Pergeseran teks berhenti (`PAUSED`), tetapi *display refresh* kolom 0–7 tetap berjalan sehingga tampilan tidak mati atau berkedip.

### 2.2 Parameter Target & Prioritas PPA
| Parameter | Target | Alasan |
|---|---|---|
| Target Clock | 50 MHz ($T_{\text{clk}} = 20\text{ ns}$) | Standar osilator board DE1-SoC dan aman untuk *timing closure* di LibreLane. |
| Pin I/O Core | 25 pin (6 input + 19 output) | Menjaga ukuran *die* agar tidak *I/O-limited*. |
| Target Open PDK | Sky130 (`sky130A`) | PDK 130 nm CMOS terbuka dengan library standar `sky130_fd_sc_hd`. |
| Prioritas PPA | Area & Power | Aplikasi HMI bekerja pada skala waktu manusia (ms), sehingga area kecil dan daya rendah lebih diprioritaskan dibanding $F_{\max}$ ekstrem. |

### 2.3 Antarmuka Core (`src/led_matrix_core.sv`)
| Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| `clk` | Input | 1 | Clock sistem 50 MHz |
| `rst_n` | Input | 1 | Reset asinkron *active-low* |
| `en` | Input | 1 | Aktifkan sistem (`0` = `IDLE`, `1` = jalan) |
| `pause` | Input | 1 | Menahan pergeseran teks (`1` = `PAUSED`) |
| `msg_sel` | Input | 1 | Memilih pesan preset (`0` = `"TELKOM  "`, `1` = `"ASD 26  "`) |
| `speed_sel` | Input | 1 | Memilih kecepatan scroll (`0` = lambat, `1` = cepat) |
| `row_out` | Output | 8 | Data 8 baris LED pada kolom aktif |
| `col_out` | Output | 8 | Sinyal pemindaian 8 kolom (*one-hot*, 0..7) |
| `fsm_state` | Output | 3 | Kode state FSM saat ini (`0..4`) |

---

## 3. Arsitektur: Control Path vs. Datapath

```mermaid
flowchart LR
    IN["Input Kontrol<br/>en, pause, msg_sel, speed_sel"] --> CTRL

    subgraph CORE["Portable Core (src/led_matrix_core.sv)"]
        subgraph CTRL["Control Path"]
            FSM["5-State Enum FSM<br/>IDLE · LOAD_CHAR · WAIT_SCROLL<br/>SHIFT_COL · PAUSED"]
            CNT["Scroll Timer<br/>(Parameterized)"]
        end
        subgraph DP["Datapath"]
            ROM["font_rom.sv<br/>(Kombinasional LUT, 12 simbol)"]
            BUF["char_buf (40-bit)<br/>+ frame_buf (64-bit Shift Reg)"]
            SCAN["display_scanner.sv<br/>(Multiplexer 8 Kolom Kontinu)"]
        end
    end

    FSM <--> CNT
    FSM -->|"char_idx"| ROM
    ROM -->|"bitmap 5x8"| BUF
    FSM -->|"shift_en, load_en"| BUF
    BUF -->|"frame_buf[63:0]"| SCAN
    SCAN --> OUT["Output LED Matrix<br/>row_out[7:0], col_out[7:0]"]
    FSM --> ST["fsm_state[2:0]"]
```

### 3.1 Control Path — FSM 5 State (`typedef enum logic [2:0]`)

```mermaid
stateDiagram-v2
    [*] --> IDLE : !rst_n
    IDLE --> LOAD_CHAR : en == 1
    LOAD_CHAR --> WAIT_SCROLL : en == 1 & !pause
    LOAD_CHAR --> PAUSED : en == 1 & pause
    LOAD_CHAR --> IDLE : en == 0
    WAIT_SCROLL --> SHIFT_COL : scroll_tick
    WAIT_SCROLL --> LOAD_CHAR : msg_sel berubah
    WAIT_SCROLL --> PAUSED : pause == 1
    WAIT_SCROLL --> IDLE : en == 0
    SHIFT_COL --> LOAD_CHAR : col_in_char == 5
    SHIFT_COL --> WAIT_SCROLL : col_in_char < 5
    SHIFT_COL --> IDLE : en == 0
    PAUSED --> WAIT_SCROLL : pause == 0 & en == 1
    PAUSED --> IDLE : en == 0
```

| State | Kode | Fungsi |
|---|---:|---|
| `IDLE` | `3'd0` | Mengosongkan `frame_buf`, mereset indeks karakter dan timer, mematikan layar. |
| `LOAD_CHAR` | `3'd1` | Memuat pola 5×8 karakter berikutnya dari `font_rom` ke `char_buf`. |
| `WAIT_SCROLL` | `3'd2` | Menghitung jeda waktu scroll sesuai `speed_sel`. |
| `SHIFT_COL` | `3'd3` | Menggeser `frame_buf` 1 kolom ke kiri dan memasukkan 1 kolom dari `char_buf` (atau spasi pada kolom ke-5). |
| `PAUSED` | `3'd4` | Menahan `frame_buf` dan timer sementara `display_scanner` tetap me-*refresh* layar. |

### 3.2 Datapath (`src/`)
1. `src/font_rom.sv` — Tabel konstanta kombinasional (`always_comb` + `case`) untuk 12 karakter unik (`' ', T, E, L, K, O, M, A, S, D, 2, 6`), tanpa BRAM/SRAM.
2. `src/display_scanner.sv` — Counter 3-bit dan multiplexer 8:1 untuk memindai kolom 0–7 selama `state != IDLE`, dengan output *registered* (`row_out`, `col_out`).
3. `src/led_matrix_core.sv` — Top *portable core* berisi FSM 5 state, timer scroll, `char_buf` (40-bit), `frame_buf` (64-bit), serta instansiasi `font_rom` dan `display_scanner`.

---

## 4. Portabilitas & Strategi Verifikasi
* **Bebas Vendor IP:** Seluruh modul di `src/` memakai SystemVerilog standar (`logic`, `always_ff`, `always_comb`, `typedef enum`). Komponen khusus board (PLL, *2-FF synchronizer*, pemetaan pin, dan 7-segment) dipisahkan di `fpga/`.
* **Golden Model:** Model referensi Python (`tb/golden_model.py`) menghitung frame acuan 64-bit untuk `"TELKOM  "` dan `"ASD 26  "` yang dicocokkan otomatis oleh *self-checking testbench* (`tb/tb_led_matrix_core.sv`).

---

## 5. Pembagian Peran Tim
| Peran | Fokus Tanggung Jawab |
|---|---|
| **RTL Designer** | Spesifikasi fungsional, perancangan FSM 5 state, implementasi `src/led_matrix_core.sv` & `src/font_rom.sv` |
| **Verification Engineer** | Implementasi `src/display_scanner.sv`, `tb/golden_model.py`, `tb/tb_led_matrix_core.sv`, lint Verilator, & analisis waveform |
| **FPGA & Physical Designer** | Manajemen repositori, wrapper & constraints FPGA DE1-SoC (`fpga/`), kompilasi Quartus, eksekusi LibreLane Sky130 (`librelane/`), & analisis log |
