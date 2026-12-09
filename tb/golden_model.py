#!/usr/bin/env python3
"""
Python Golden Reference Model — LED Matrix 8x8 Running Text Controller
Project : Tugas Besar ACK3DAB3 — Aplikasi Sistem Digital (W12)

Memodelkan FSM 5 state + shift register 8x8 dari src/led_matrix_core.sv secara
cycle-accurate dan menghasilkan frame acuan 64-bit untuk self-checking testbench.

Outputs:
  - tb/expected_frames.hex : 3 frame 64-bit acuan (Test 3a, Test 3b Slow, Test 4)
  - tb/ascii_preview.txt   : Tampilan 8x8 ASCII (# nyala, . mati)
"""

from pathlib import Path

# Parameter simulasi (sama persis dengan tb/tb_led_matrix_core.sv)
SCAN_DIV = 4
SCROLL_DIV_SLOW = 8
SCROLL_DIV_FAST = 4

# Kode FSM 5 state (sama dengan typedef enum di src/led_matrix_core.sv)
IDLE = 0
LOAD_CHAR = 1
WAIT_SCROLL = 2
SHIFT_COL = 3
PAUSED = 4

# Tabel font 5x8 (sama persis dengan src/font_rom.sv)
GLYPHS = {
    " ": [0x00, 0x00, 0x00, 0x00, 0x00],
    "T": [0x01, 0x01, 0x7F, 0x01, 0x01],
    "E": [0x7F, 0x49, 0x49, 0x49, 0x41],
    "L": [0x7F, 0x40, 0x40, 0x40, 0x40],
    "K": [0x7F, 0x08, 0x14, 0x22, 0x41],
    "O": [0x3E, 0x41, 0x41, 0x41, 0x3E],
    "M": [0x7F, 0x02, 0x0C, 0x02, 0x7F],
    "A": [0x7E, 0x09, 0x09, 0x09, 0x7E],
    "S": [0x46, 0x49, 0x49, 0x49, 0x31],
    "D": [0x7F, 0x41, 0x41, 0x22, 0x1C],
    "2": [0x62, 0x51, 0x49, 0x49, 0x46],
    "6": [0x3C, 0x4A, 0x49, 0x49, 0x30],
}

MESSAGES = {
    0: "TELKOM  ",
    1: "ASD 26  ",
}


def pack_frame64(cols: list[int]) -> int:
    val = 0
    for c in range(8):
        val |= (cols[c] & 0xFF) << (c * 8)
    return val


def render_ascii(frame64: int) -> str:
    lines = ["+--------+"]
    for r in range(8):
        row_str = "".join("#" if ((frame64 >> (c * 8 + r)) & 1) else "." for c in range(8))
        lines.append(f"|{row_str}|")
    lines.append("+--------+")
    return "\n".join(lines)


class LedMatrixGoldenModel:
    """Model referensi perilaku FSM 5 state + Datapath led_matrix_core.sv."""

    def __init__(self) -> None:
        self.reset()

    def reset(self) -> None:
        self.state = IDLE
        self.frame_buf = [0x00] * 8  # col 0 (kiri) .. col 7 (kanan)
        self.char_buf = [0x00] * 5   # col 0 .. col 4
        self.char_idx = 0
        self.col_in_char = 0
        self.msg_latched = 0
        self.scroll_cnt = 0

    def run_cycles(
        self,
        n: int,
        rst_n: int = 1,
        en: int = 1,
        pause: int = 0,
        msg_sel: int = 0,
        speed_sel: int = 1,
    ) -> None:
        for _ in range(n):
            if rst_n == 0:
                self.reset()
                continue

            ch = MESSAGES[msg_sel & 1][self.char_idx & 7]
            rom_glyph = GLYPHS[ch]
            scroll_limit = SCROLL_DIV_FAST if speed_sel else SCROLL_DIV_SLOW
            scroll_tick = 1 if self.scroll_cnt >= (scroll_limit - 1) else 0
            next_col = self.char_buf[self.col_in_char] if self.col_in_char < 5 else 0x00

            # Hitung next_state (sama persis dengan always_comb di RTL)
            st = self.state
            if st == IDLE:
                nxt = LOAD_CHAR if en else IDLE
            elif st == LOAD_CHAR:
                nxt = IDLE if not en else (PAUSED if pause else WAIT_SCROLL)
            elif st == WAIT_SCROLL:
                if not en:
                    nxt = IDLE
                elif pause:
                    nxt = PAUSED
                elif msg_sel != self.msg_latched:
                    nxt = LOAD_CHAR
                elif scroll_tick:
                    nxt = SHIFT_COL
                else:
                    nxt = WAIT_SCROLL
            elif st == SHIFT_COL:
                if not en:
                    nxt = IDLE
                elif self.col_in_char == 5:
                    nxt = LOAD_CHAR
                else:
                    nxt = WAIT_SCROLL
            elif st == PAUSED:
                nxt = IDLE if not en else (WAIT_SCROLL if not pause else PAUSED)
            else:
                nxt = IDLE

            # Update register secara simultan (NBA)
            if st == IDLE:
                self.frame_buf = [0x00] * 8
                self.char_idx = 0
                self.col_in_char = 0
                self.scroll_cnt = 0
                self.msg_latched = msg_sel
            elif st == LOAD_CHAR:
                self.char_buf = list(rom_glyph)
                self.col_in_char = 0
                self.scroll_cnt = 0
                self.msg_latched = msg_sel
            elif st == WAIT_SCROLL:
                if msg_sel != self.msg_latched:
                    self.char_idx = 0
                    self.col_in_char = 0
                    self.scroll_cnt = 0
                elif scroll_tick:
                    self.scroll_cnt = 0
                elif (not pause) and en:
                    self.scroll_cnt += 1
            elif st == SHIFT_COL:
                if en:
                    self.frame_buf = self.frame_buf[1:] + [next_col]
                    if self.col_in_char == 5:
                        self.col_in_char = 0
                        self.char_idx = (self.char_idx + 1) & 7
                    else:
                        self.col_in_char += 1
                self.scroll_cnt = 0
            elif st == PAUSED:
                pass

            self.state = nxt


def main() -> None:
    tb_dir = Path(__file__).resolve().parent
    m = LedMatrixGoldenModel()
    expected: list[tuple[str, int]] = []

    # Test 1: Reset (3 cyc) & IDLE (4 cyc)
    m.run_cycles(3, rst_n=0, en=0, pause=0, msg_sel=0, speed_sel=1)
    m.run_cycles(4, rst_n=1, en=0, pause=0, msg_sel=0, speed_sel=1)

    # Test 2 & 3a: Scroll kiri "TELKOM  " FAST (70 cyc) lalu PAUSE (36 cyc)
    m.run_cycles(70, en=1, pause=0, msg_sel=0, speed_sel=1)
    m.run_cycles(36, en=1, pause=1, msg_sel=0, speed_sel=1)
    expected.append(("Frame 0 — Test 3a: PAUSED 'TELKOM' (Fast Scroll)", pack_frame64(m.frame_buf)))

    # Test 3b: Resume pada kecepatan SLOW (30 cyc) lalu PAUSE (36 cyc)
    m.run_cycles(30, en=1, pause=0, msg_sel=0, speed_sel=0)
    m.run_cycles(36, en=1, pause=1, msg_sel=0, speed_sel=0)
    expected.append(("Frame 1 — Test 3b: Resume 'TELKOM' (Slow Scroll)", pack_frame64(m.frame_buf)))

    # Test 4: Ganti pesan dinamis ke "ASD 26  " FAST (65 cyc) lalu PAUSE (36 cyc)
    m.run_cycles(65, en=1, pause=0, msg_sel=1, speed_sel=1)
    m.run_cycles(36, en=1, pause=1, msg_sel=1, speed_sel=1)
    expected.append(("Frame 2 — Test 4: Dynamic Switch 'ASD 26' (Fast)", pack_frame64(m.frame_buf)))

    # Test 5: Disable -> IDLE (5 cyc)
    m.run_cycles(5, en=0, pause=0, msg_sel=1, speed_sel=1)

    hex_path = tb_dir / "expected_frames.hex"
    hex_path.write_text("\n".join(f"{val:016X}" for _, val in expected) + "\n", encoding="utf-8")

    lines = ["=== PYTHON GOLDEN MODEL — EXPECTED 8x8 FRAMES ===", ""]
    for title, val in expected:
        lines.append(f"{title}  [0x{val:016X}]")
        lines.append(render_ascii(val))
        lines.append("")
    preview_path = tb_dir / "ascii_preview.txt"
    preview_path.write_text("\n".join(lines), encoding="utf-8")

    print(f"[GOLDEN] Generated {len(expected)} reference 8x8 frames -> {hex_path}")
    for title, val in expected:
        print(f"  - {title}: 0x{val:016X}")


if __name__ == "__main__":
    main()
