# Spesifikasi & Arsitektur Sistem — W11
## LED Matrix 8×8 Running Text Controller

> **Mata Kuliah:** ACK3DAB3 — Aplikasi Sistem Digital (S1 Teknik Komputer, Telkom University)  
> **Tema:** 07 — Human-Machine Interface (HMI)  
> **Judul:** LED Matrix Running Text  
> **Tahap:** W11 — *Kick-off & RTL Design* (mengacu Slide 5 & Slide 17 Panduan Final Project)

---

## 1. Masalah Nyata (*Real Use* — Slide 17 #1)
Papan teks berjalan berbasis LED Matrix banyak digunakan pada sistem informasi publik (penunjuk status ruangan, nomor antrean, dan papan pengumuman digital). Sistem membutuhkan kontroler digital yang mampu menggeser karakter teks secara mulus, melakukan *display refresh* (multiplexing kolom) secara kontinu tanpa berkedip, serta merespons kontrol pengguna (*enable*, *pause*, ganti pesan, dan kecepatan) secara *real-time* dengan ukuran rangkaian yang ringkas dan hemat daya.

---

## 2. Spesifikasi IC (*Write the Spec Like an IC Engineer* — Slide 5 & Slide 17 #2)

### 2.1 Kebutuhan Fungsional
1. **Teks Berjalan (*Running Text*) 8×8:** Menggeser teks dari kanan ke kiri pada matriks 8 kolom × 8 baris dengan jarak 1 kolom kosong antar karakter.
2. **2 Pesan Preset (`msg_sel`):**
   - `msg_sel = 0`: `"TELKOM  "` (8 karakter)
   - `msg_sel = 1`: `"ASD 26  "` (8 karakter)
3. **2 Pilihan Kecepatan Scroll (`speed_sel`):**
   - `speed_sel = 0`: Lambat (200 ms/kolom pada 50 MHz)
   - `speed_sel = 1`: Cepat (100 ms/kolom pada 50 MHz)
   - *Catatan:* Nilai *divider* dibuat memakai `parameter` agar saat simulasi (W12) bisa diperkecil.
4. **Kontrol Alur Pengguna (`en`, `pause`):**
   - `en = 0`: Mesin diam di `IDLE`, layar mati (`0x00`).
   - `en = 1, pause = 0`: Teks berjalan normal.
   - `en = 1, pause = 1`: Pergeseran teks berhenti (`PAUSED`), tetapi *display refresh* kolom 0–7 tetap berjalan sehingga tampilan tidak mati/berkedip.

### 2.2 Parameter Utama & Prioritas PPA
| Parameter | Target | Alasan |
|---|---|---|
| **Target Clock** | **50 MHz** ($T_{\text{clk}} = 20\text{ ns}$) | Standar umum FPGA dan nyaman untuk *timing closure* di LibreLane. |
| **Jumlah Pin I/O Core** | **25 pin** (6 input + 19 output) | Ramping agar ukuran *die* di LibreLane tidak terkunci oleh jumlah pin (*I/O-limited*). |
| **Target Open PDK** | **Sky130 (`sky130A`)** | PDK terbuka 130 nm utama di materi kuliah. |
| **Prioritas PPA** | **Area & Power** | Interaksi HMI berjalan pada skala waktu manusia (ms), sehingga luas silikon kecil & daya rendah lebih penting daripada $F_{\max}$ ekstrem. |

### 2.3 Daftar Antarmuka Core (`src/led_matrix_core.sv`)
| Nama Port | Arah | Lebar | Fungsi |
|---|---|---:|---|
| `clk` | Input | 1 | Clock sistem 50 MHz |
| `rst_n` | Input | 1 | Reset asinkron *active-low* |
| `en` | Input | 1 | Mengaktifkan sistem (`0` = `IDLE`, `1` = jalan) |
| `pause` | Input | 1 | Menahan pergeseran teks (`1` = `PAUSED`) |
| `msg_sel` | Input | 1 | Memilih pesan preset (`0` = `"TELKOM  "`, `1` = `"ASD 26  "`) |
| `speed_sel` | Input | 1 | Memilih kecepatan *scroll* (`0` = lambat, `1` = cepat) |
| `row_out` | Output | 8 | Data 8 baris LED yang aktif pada kolom terpilih |
| `col_out` | Output | 8 | Sinyal pemindaian 8 kolom (*one-hot*, aktif bergantian 0..7) |
| `fsm_state` | Output | 3 | Kode state FSM saat ini (`0..4`) untuk pemantauan & verifikasi |

---

## 3. Partisi Arsitektur: Control Path vs Datapath (Slide 5 & Slide 17 #2)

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
Memenuhi syarat Slide 5 (*enum-encoded FSM with at least 4 states*):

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
    SHIFT_COL --> LOAD_CHAR : col_in_char == 5 (selesai 1 huruf)
    SHIFT_COL --> WAIT_SCROLL : col_in_char < 5
    SHIFT_COL --> IDLE : en == 0
    PAUSED --> WAIT_SCROLL : pause == 0 & en == 1
    PAUSED --> IDLE : en == 0
```

| State | Kode | Tugas Utama |
|---|---:|---|
| `IDLE` | `3'd0` | Mengosongkan `frame_buf`, mereset indeks karakter & timer, layar mati. |
| `LOAD_CHAR` | `3'd1` | Mengambil pola 5×8 karakter berikutnya dari `font_rom` ke `char_buf`. |
| `WAIT_SCROLL` | `3'd2` | Menghitung jeda waktu *scroll* sesuai `speed_sel`. |
| `SHIFT_COL` | `3'd3` | Menggeser `frame_buf` 1 kolom ke kiri dan memasukkan 1 kolom dari `char_buf` (atau spasi pada kolom ke-5). |
| `PAUSED` | `3'd4` | Menahan `frame_buf` dan timer sementara `display_scanner` tetap me-*refresh* layar. |

### 3.2 Datapath (3 Modul Kecil di `src/`)
1. **`src/font_rom.sv`** — Tabel konstanta kombinasional (`always_comb` + `case`) untuk 12 karakter unik (`' ', T, E, L, K, O, M, A, S, D, 2, 6`). Tanpa BRAM/SRAM.
2. **`src/display_scanner.sv`** — Counter 3-bit + multiplexer 8:1 untuk memindai kolom 0–7 terus-menerus selama `state != IDLE`, dengan output *registered* (`row_out`, `col_out`).
3. **`src/led_matrix_core.sv`** — Modul top *portable core* berisi FSM 5 state, timer *scroll*, `char_buf` (40-bit), `frame_buf` (64-bit), serta instansiasi `font_rom` dan `display_scanner`.

---

## 4. Portabilitas & Rencana Golden Model (Slide 17 #2 & #3)
- **Bebas Vendor Lock-In:** Seluruh file di `src/` hanya memakai SystemVerilog murni (`logic`, `always_ff`, `always_comb`, `typedef enum`). Tidak ada PLL, pin mapping, *debouncer* tombol fisik, atau SRAM/BRAM macro di dalam *core* — semuanya nanti dipisah di `fpga/` pada W12.
- **Rencana Golden Model (W12):** Skrip Python sederhana yang memodelkan pergeseran kolom `frame_buf` 8×8 untuk `"TELKOM  "` dan `"ASD 26  "` serta menghasilkan frame acuan yang dibandingkan otomatis oleh *self-checking testbench* (`PASS/FAIL`).

---

## 5. Ruang Lingkup (*Scope*) & Pembagian Tim 3 Orang (Slide 17 #4 & Slide 8)

### 5.1 Batasan Fitur (*Core vs Nice-to-Have*)
- **Core Wajib (target lulus W12 & W13):** Running text 2 pesan, 2 kecepatan, *pause/resume*, *display refresh* 8 kolom kontinu, FSM 5 state `enum`, *self-checking testbench* PASS, FPGA wrapper, LibreLane Sky130 (DRC 0, LVS clean, timing met).
- **Nice-to-Have (hanya jika selesai lebih cepat):** Perbandingan Cross-PDK Sky130 vs GF180MCU atau penambahan PWM kecerahan.

### 5.2 Pembagian Peran & Kepemilikan Modul (Rotasi Peran Tim 3 Orang — Semua Aktif di W11)
| Anggota | Nama / NIM | Peran Utama | Tugas Nyata di W11 (Sekarang) | Tugas Lanjutan (W12–W16) |
|---|---|---|---|---|
| **Anggota 1** | `[Isi Nama / NIM]` | **RTL Designer** | Menyusun spesifikasi fungsional, merancang FSM 5 state, menulis `src/led_matrix_core.sv` & `src/font_rom.sv` | Review lint & revisi RTL bila ada bug di W12, BAB I–III laporan |
| **Anggota 2** | `[Isi Nama / NIM]` | **Verification Engineer** | Merancang rencana skenario uji & spesifikasi Golden Model Python, menulis `src/display_scanner.sv` | Implementasi `tb/` (Golden Model, *self-checking TB*, Verilator lint, `.vcd`) di W12, BAB IV–V laporan |
| **Anggota 3** | `[Isi Nama / NIM]` | **Physical & FPGA Designer** | Membuat & menata repo GitHub tim (5 folder resmi), audit *pin budget* (25 pin) & portabilitas bebas vendor IP, penentuan target PPA & Sky130, pemetaan awal pin FPGA DE1-SoC, persiapan *tools* | Implementasi `fpga/` (wrapper, constraints, laporan ALM & $F_{\max}$) di W12; eksekusi `librelane/` Sky130 + analisis log Yosys/OpenSTA/OpenROAD & KLayout di W13; BAB VI–VII laporan |
