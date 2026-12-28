"""Run Pulse Z80 loading checks on the local PT2/PT3 collection (read only)."""
from collections import Counter
import os
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
os.chdir(root)
build = Path("build")
build.mkdir(exist_ok=True)
files = sorted(p for p in Path("Music").rglob("*")
               if p.suffix.lower() in {".pt3", ".pt2"} and p.is_file())
with (build/"modules.lst").open("wb") as stream:
    for path in files:
        text = str(path).encode("utf-16le")
        stream.write(struct.pack("<H", len(text)//2)+text)
fixture = next(p for p in files if p.suffix.lower()==".pt3" and
               str(p).isascii() and 132 <= p.stat().st_size <= 45056)
with TemporaryDirectory(dir=build) as tmp:
    seed = Path(tmp)/"seed.pt3"
    seed.write_bytes(fixture.read_bytes())
    subprocess.run([str(Path("tests/run.bat")),str(seed.relative_to(root) if seed.is_absolute() else seed)],
                   env=dict(os.environ,PULSE_CORPUS="1"),check=True)
rows = (build/"results.tsv").read_text().splitlines()
assert len(rows)==len(files)
status = {0:"OK", 3:"Rejected", 100:"Not listed", 101:"Data mismatch"}
counts = Counter()
with (build/"music-check.tsv").open("w",encoding="utf-8-sig") as report:
    print("File","Size","Result","Stage",sep="\t",file=report)
    for path,row in zip(files,rows):
        index,size,code,stage = map(int,row.split())
        assert files[index]==path
        result=status.get(code, f"Error {code}")
        counts[path.suffix.lower(),result]+=1
        print(path,size,result,stage,sep="\t",file=report)
for key,n in sorted(counts.items()):
    print(*key,n)
