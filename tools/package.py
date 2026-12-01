"""Build the installable CurseForge ZIP from the addon's TOC and icon."""

from pathlib import Path
import re
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


def build():
    root = Path(__file__).resolve().parents[1]
    addon = root / "RogueParty"  # Stable folder name for in-place upgrades.
    toc = addon / f"{addon.name}.toc"
    manifest = toc.read_text(encoding="utf-8")
    version = re.search(r"^## Version: ([0-9]+\.[0-9]+\.[0-9]+)$", manifest, re.M)[1]
    entries = [line.strip() for line in manifest.splitlines() if line.strip() and not line.startswith("#")]
    icon = re.search(r"^## IconTexture: Interface\\AddOns\\RogueParty\\([\w-]+)$", manifest, re.M)[1]
    files = [toc, addon / f"{icon}.tga", *(addon / name for name in entries)]
    target = root / "release" / f"Musterbell-{version}.zip"
    target.parent.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=target.parent) as workspace:
        temporary = Path(workspace) / target.name
        with ZipFile(temporary, "w") as archive:
            for file in files:
                name = file.relative_to(root).as_posix()
                info = ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
                info.compress_type = ZIP_DEFLATED
                archive.writestr(info, file.read_bytes())
        with ZipFile(temporary) as archive:
            assert archive.testzip() is None
        temporary.replace(target)
    return target


if __name__ == "__main__":
    print(build())
