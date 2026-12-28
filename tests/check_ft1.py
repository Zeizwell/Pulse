"""Compare FT1 in Pulse with the original FT2 comparator on local FTC files."""
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
os.chdir(root)
modules = Path("../FT2/Modules for test")
files = sorted(p for base in (Path("Music"), modules) for p in base.rglob("*.ftc") if p.is_file())
if not files:
    raise SystemExit("No local .ftc files")
fixture = next(p for p in modules.rglob("*.pt3") if "Stellar One" in p.name)
listing = Path("build/ft-list.txt")
listing.parent.mkdir(exist_ok=True)
listing.write_text("".join(str(p) + "\n" for p in files), encoding="mbcs")
env = dict(os.environ, PULSE_FTC_LIST=str(listing), PULSE_FTC_TEST=str(files[0]),
           PULSE_LOOP_TEST="1")
subprocess.run([r"tests\run.bat", str(fixture)], env=env, check=True)
