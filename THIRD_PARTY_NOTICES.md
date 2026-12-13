# Third-Party Notices

This repository (scripts, docs and brand assets) contains no third-party code.

- `scripts/bundle_vicesuite.ps1` uses Windows PowerShell and the [GitHub CLI](https://cli.github.com/) (MIT), which are installed separately and not redistributed here.
- `tools/make_assets.py` uses [Pillow](https://python-pillow.org/) (MIT-CMU) and [NumPy](https://numpy.org/) (BSD-3-Clause), installed separately with pip.
- `ViceSuite-AllInOne.zip` on the Releases page repackages the five ViceSuite mods unchanged. Their third-party components, including Dear ImGui (MIT), MinHook (BSD-2-Clause) and VISE (MIT), are listed in each mod's `THIRD_PARTY_NOTICES.md`, which the bundle carries in `docs\<Mod>\`.
