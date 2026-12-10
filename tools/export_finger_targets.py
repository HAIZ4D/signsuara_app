# Prints kSignFingerTargets for lib/learn/sign_targets.dart (README.md, "Learn"): where each finger
# should be for each sign in Sign Quest = the average raw flex value (thumb, index, middle, ring,
# pinky) of the training rows of that sign. Read-only on C:\signsuara_ml\signsuara_data_v2.csv and
# signs.json. Only the part of each recording the model looks at (38 rows = 1.5 s), because newer
# recordings start with the hand on the lap: static signs = the HELD part (last 38 rows), moving
# signs = 38 rows around the movement (`movement_centre` from the ML folder's features.py, the same
# centre train_v2.py uses).
#
# Rows with a 4095 reading are left out (the flex ADC's top value = a loose contact, not a finger).
# Rest is left out (Sign Quest never asks for it). For each sign the comment shows how many rows and
# recordings went in, and the spread (standard deviation) of each finger, to judge the tolerance.
#
# Run:  python tools/export_finger_targets.py   then paste the output over the map in sign_targets.dart.
import json, sys
import pandas as pd

sys.path.insert(0, r"C:\signsuara_ml")
from features import add_acc, movement_centre  # noqa: E402

DATA = r"C:\signsuara_ml\signsuara_data_v2.csv"
SIGNS = r"C:\signsuara_ml\signs.json"
FINGERS = ["thumb", "index", "middle", "ring", "pinky"]
HELD = 38  # rows: the window size of the model

df = add_acc(pd.read_csv(DATA))
with open(SIGNS, encoding="utf-8") as fh:
    static = {s for s, kind in json.load(fh).items() if kind == "static"}


def seen(g):
    """The 38 rows of a recording that the model's main training window covers."""
    g = g.reset_index(drop=True)
    if g.label.iloc[0] in static:
        return g.tail(HELD)
    start = min(max(movement_centre(g) - HELD // 2, 0), len(g) - HELD)
    return g.iloc[start:start + HELD]


held = df.groupby("rep_id", group_keys=False).apply(seen)
glitch = (held[FINGERS] == 4095).any(axis=1)
clean = held[~glitch & (held.label != "Rest")]
print(f"// {len(held)} rows used, {int(glitch.sum())} with a 4095 glitch left out.", file=sys.stderr)

print("const kSignFingerTargets = <String, List<double>>{")
for label, g in sorted(clean.groupby("label"), key=lambda item: item[0]):
    means = ", ".join(str(round(v)) for v in g[FINGERS].mean())
    spread = ", ".join(str(round(v)) for v in g[FINGERS].std(ddof=0))
    part = "held rows" if label in static else "rows around the movement"
    print(f"  '{label}': [{means}], // {len(g)} {part}, {g.rep_id.nunique()} recordings; spread {spread}")
print("};")
