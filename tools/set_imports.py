"""Import settings for the baked maps.
The alpha channel is AO / roughness / a tint mask, never transparency, so "fix alpha border" must stay off:
it repaints colour wherever alpha is 0 and used to leave dark untinted patches on faces.
People, hands and guns are stored uncompressed; everything else is ETC2/S3TC."""
import glob, re, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
HQ = ["man_tee", "man_hood", "woman", "man_big", "cop", "swat", "goon", "fp_r", "fp_l", "m1911", "gold1911", "revolver", "shotgun"]
for f in glob.glob("assets/**/*.png.import", recursive=True):
    n = os.path.basename(f)[:-11]; s = open(f).read(); icon = f.startswith("assets/icons"); raw = icon or n[:-2] in HQ
    t = re.sub(r"compress/mode=\d", f"compress/mode={0 if raw else 2}", s); t = re.sub(r"mipmaps/generate=\w+", f"mipmaps/generate={'false' if icon else 'true'}", t)
    if f.startswith("assets/models"): t = re.sub(r"process/fix_alpha_border=\w+", "process/fix_alpha_border=false", t)
    if t != s: open(f, "w").write(t)
