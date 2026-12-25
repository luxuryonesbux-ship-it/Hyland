"""Keeps normal-delta maps of people, hands and guns uncompressed; everything else is ETC2/S3TC."""
import glob, re, sys, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
HQ = ["man_tee", "man_hood", "woman", "man_big", "cop", "swat", "goon", "fp_r", "fp_l", "m1911", "gold1911", "revolver", "shotgun"]
for f in glob.glob("assets/**/*.png.import", recursive=True):
    n = os.path.basename(f)[:-11]; s = open(f).read(); raw = f.startswith("assets/icons") or (n.endswith("_n") and n[:-2] in HQ)
    t = re.sub(r"compress/mode=\d", f"compress/mode={0 if raw else 2}", s); t = re.sub(r"mipmaps/generate=\w+", f"mipmaps/generate={'false' if f.startswith('assets/icons') else 'true'}", t)
    if t != s: open(f, "w").write(t)
