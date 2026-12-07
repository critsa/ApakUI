# ApakUI_oUF

A private copy of the oUF unit frame framework (version 7.0.16, see `README.md`, `CHANGELOG.md` and `LICENSE`
of the original), kept inside the ApakUI suite so that `ApakUI_UnitFrames` depends on this folder only and can
never be mixed up with the original `oUF` folder or with other addons that use it.

The original oUF can be downloaded here:
<https://www.curseforge.com/wow/addons/ouf/files/all?page=1&pageSize=20&version=7.3.5&showAlphaFiles=hide>

What differs from the original oUF:
- the folder and the toc are named `ApakUI_oUF`, and the toc says `## X-oUF: ApakUI_oUF`, so the library's global is
  `ApakUI_oUF` (not `oUF`);
- the secure frame that hides the unit frames in a pet battle is called `ApakUI_PetBattleFrameHider`, so the two
  copies share no named frame.

Nothing else was changed. The attribute names (`oUF-initialConfigFunction` and so on) and the virtual templates keep
the original names (they are per frame, so two copies do not clash).
