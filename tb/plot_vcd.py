#!/usr/bin/env python3
"""
VCD Waveform Plotter (Pure Python + Matplotlib)
Menghasilkan gambar waveform PNG dari tb/led_matrix.vcd untuk laporan & presentasi.
"""

from pathlib import Path
import matplotlib.pyplot as plt


def parse_vcd(vcd_path: Path, target_signals: list[str]) -> tuple[dict[str, list[tuple[int, int]]], int]:
    id_to_name: dict[str, str] = {}
    scope: list[str] = []
    traces: dict[str, list[tuple[int, int]]] = {s: [] for s in target_signals}
    cur_time = 0
    max_time = 0

    with vcd_path.open("r", encoding="utf-8", errors="ignore") as f:
        in_header = True
        for raw in f:
            line = raw.strip()
            if not line:
                continue
            if in_header:
                if line.startswith("$scope"):
                    parts = line.split()
                    if len(parts) >= 3:
                        scope.append(parts[2])
                elif line.startswith("$upscope"):
                    if scope:
                        scope.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    if len(parts) >= 5:
                        sym, sig = parts[3], parts[4]
                        if len(scope) == 1 and sig in target_signals and sym not in id_to_name:
                            id_to_name[sym] = sig
                elif line.startswith("$enddefinitions"):
                    in_header = False
            else:
                if line.startswith("#"):
                    cur_time = int(line[1:])
                    max_time = max(max_time, cur_time)
                elif line[0] in ("0", "1", "x", "X", "z", "Z"):
                    sym = line[1:].strip()
                    if sym in id_to_name:
                        traces[id_to_name[sym]].append((cur_time, 1 if line[0] == "1" else 0))
                elif line[0] in ("b", "B"):
                    parts = line.split()
                    if len(parts) == 2 and parts[1] in id_to_name:
                        bits = parts[0][1:].replace("x", "0").replace("X", "0").replace("z", "0").replace("Z", "0")
                        traces[id_to_name[parts[1]]].append((cur_time, int(bits, 2) if bits else 0))

    return traces, max_time


def plot_window(
    traces: dict[str, list[tuple[int, int]]],
    signals: list[tuple[str, bool]],
    t_start: int,
    t_end: int,
    title: str,
    out_png: Path,
) -> None:
    fig, axes = plt.subplots(len(signals), 1, figsize=(14, 1.05 * len(signals)), sharex=True)
    fig.suptitle(title, fontsize=13, fontweight="bold", y=0.995)

    state_labels = {0: "IDLE", 1: "LOAD", 2: "WAIT", 3: "SHIFT", 4: "PAUSE"}

    for ax, (sig, is_bus) in zip(axes, signals):
        pts = traces.get(sig, [])
        val = 0
        xs, ys = [], []
        for t, v in pts:
            if t <= t_start:
                val = v
            elif t <= t_end:
                if not xs:
                    xs.append(t_start)
                    ys.append(val)
                xs.append(t)
                ys.append(v)
                val = v
        if not xs:
            xs, ys = [t_start, t_end], [val, val]
        else:
            xs.append(t_end)
            ys.append(ys[-1])

        ax.set_ylabel(sig, rotation=0, ha="right", va="center", fontsize=9, fontweight="bold")
        ax.set_yticks([])
        ax.grid(axis="x", linestyle="--", alpha=0.35)

        if not is_bus:
            ax.step(xs, ys, where="post", linewidth=1.4, color="#1565c0")
            ax.fill_between(xs, ys, step="post", alpha=0.14, color="#1565c0")
            ax.set_ylim(-0.2, 1.35)
        else:
            ax.set_ylim(0, 1)
            for i in range(len(xs) - 1):
                x0, x1, v = xs[i], xs[i + 1], ys[i]
                if x1 - x0 <= 0:
                    continue
                color = "#fff3e0" if sig == "fsm_state" else "#e8f5e9"
                ax.axvspan(x0, x1, ymin=0.12, ymax=0.88, facecolor=color, edgecolor="#37474f", linewidth=0.8)
                if (x1 - x0) >= (t_end - t_start) * 0.028:
                    lbl = state_labels.get(v, str(v)) if sig == "fsm_state" else f"0x{v:02X}"
                    ax.text((x0 + x1) / 2, 0.5, lbl, ha="center", va="center", fontsize=7.5, fontweight="bold")

    axes[-1].set_xlabel("Time (ps)  [1 clock cycle = 20,000 ps = 20 ns @ 50 MHz]", fontsize=10)
    axes[-1].set_xlim(t_start, t_end)
    plt.tight_layout(rect=[0.08, 0.01, 0.99, 0.97])
    fig.savefig(out_png, dpi=180)
    plt.close(fig)
    print(f"[PLOT] Saved waveform -> {out_png}")


def main() -> None:
    tb_dir = Path(__file__).resolve().parent
    vcd_path = tb_dir / "led_matrix.vcd"
    if not vcd_path.exists():
        raise FileNotFoundError(f"VCD not found: {vcd_path}")

    signals = [
        ("clk", False),
        ("rst_n", False),
        ("en", False),
        ("pause", False),
        ("msg_sel", False),
        ("speed_sel", False),
        ("fsm_state", True),
        ("col_out", True),
        ("row_out", True),
    ]
    traces, max_t = parse_vcd(vcd_path, [s for s, _ in signals])

    plot_window(traces, signals, 0, max_t, "LED Matrix Core — Full Verification Waveform (5 Scenarios)", tb_dir / "waveform_full.png")
    plot_window(traces, signals, 0, min(max_t, 2_400_000), "Zoom 1: Reset, Scroll 'TELKOM' & Continuous Refresh during PAUSED", tb_dir / "waveform_scroll_pause.png")
    plot_window(traces, signals, min(max_t, 3_500_000), max_t, "Zoom 2: Dynamic Message Switch ('ASD 26') & Return to IDLE", tb_dir / "waveform_msg_switch.png")


if __name__ == "__main__":
    main()
