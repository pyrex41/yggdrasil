"""Check the PE machine before packaging the two independent application builds."""
from pathlib import Path
from sys import argv
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

app, arch, runtime = argv[1:]
machine = {"arm64": 0xAA64, "x86_64": 0x8664}[arch]
root = Path("first")
image = "ygg-image.exe" if app == "yggdrasil" else "bifrost-image.exe"
for path in [Path(runtime), root / image, root / f"{app}-single.exe",
             root / "shen-fs.dll", root / "shen-process.dll"]:
    data = path.read_bytes()
    offset = int.from_bytes(data[60:64], "little")
    if data[:2] != b"MZ" or data[offset:offset + 6] != b"PE\0\0" + machine.to_bytes(2, "little"):
        raise SystemExit(f"{path} is not a {arch} PE file")
    print(f"{path.name} verified as {arch}")

with ZipFile(f"release/{app}-shen-windows-{arch}.zip", "w") as archive:
    for path in sorted(root.rglob("*")):
        if path.is_file():
            archive.writestr(ZipInfo(path.relative_to(root).as_posix()), path.read_bytes(),
                             compress_type=ZIP_DEFLATED)
