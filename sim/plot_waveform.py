"""Plot key signals from sim/waves.vcd -> sim/waveforms/crossing_sequence.png"""
import re, os
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt

SIGS = ["sensor_in","sensor_out","road_green","road_yellow","road_red",
        "gate_close","gate_open","buzzer","warning_lamp"]
ids, data, t = {}, {s: [(0,0)] for s in SIGS}, 0
scope_ok = True
with open(os.path.join(os.path.dirname(__file__), "waves.vcd")) as f:
    for line in f:
        line = line.strip()
        m = re.match(r"\$var \w+ \d+ (\S+) (\w+)", line)
        if m and m.group(2) in SIGS and m.group(2) not in ids.values():
            ids[m.group(1)] = m.group(2)
        elif line.startswith("#"): t = int(line[1:])
        elif line and line[0] in "01xz" and line[1:] in ids:
            data[ids[line[1:]]].append((t, int(line[0]) if line[0] in "01" else 0))

end = t / 1000.0
fig, axs = plt.subplots(len(SIGS), 1, figsize=(14, 6.5), sharex=True)
for ax, s in zip(axs, SIGS):
    xs = [p[0]/1000 for p in data[s]] + [end]
    ys = [p[1] for p in data[s]] + [data[s][-1][1]]
    ax.step(xs, ys, where="post", lw=1.4)
    ax.set_ylim(-0.2, 1.3); ax.set_yticks([])
    ax.set_ylabel(s, rotation=0, ha="right", va="center", fontsize=9)
    for sp in ("top","right"): ax.spines[sp].set_visible(False)
axs[-1].set_xlabel("time (ns)")
fig.suptitle("Level crossing controller - simulation waveform (all 8 test scenarios)")
plt.tight_layout()
os.makedirs(os.path.join(os.path.dirname(__file__), "waveforms"), exist_ok=True)
plt.savefig(os.path.join(os.path.dirname(__file__), "waveforms", "crossing_sequence.png"), dpi=130)
