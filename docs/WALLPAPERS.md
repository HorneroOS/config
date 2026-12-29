# Wallpaper sources, packaging, and provenance

HorneroOS keeps theme recipes in `profiles/themes/<theme-id>/theme.json` and the selection index in `profiles/themes/wallpapers.manifest.json`. `catalogue/registry.json` is generated from those recipes with `scripts/generate-catalogue.py`; do not edit it by hand.

The reusable config package ships its 5 MIT procedural flagship SVG wallpapers (`assets/brand/wallpaper/`) and 49 curated wallpapers under `assets/wallpapers/<category>/` (4 verified CC BY 2.0 / CC BY-SA 4.0 Argentine landscape photographs, 13 `ai-generated`, and 32 `pending-review`), catalogued in `profiles/themes/wallpaper-collection.json` and `profiles/themes/wallpaper-provenance.json`. **License & provenance policy (enforced in CI via `scripts/validate-wallpapers.py`): every shipped wallpaper must declare an explicit `reviewStatus` (`verified` | `ai-generated` | `pending-review`); `verified` entries require an approved redistributable license (`CC BY 2.0`, `CC BY-SA 4.0`, `CC0 1.0`, `CC0`, `MIT`) and full attribution, while `ai-generated` and `pending-review` entries require explicit `sourceHint` and `reviewNotes`. Static rasters stay at or below 2 MiB (`2,097,152 B`) and animated GIFs at or below 5 MiB (`5,242,880 B`).** The factory default remains the procedural Signal Night (MIT).

## Photo source of truth

`profiles/themes/wallpaper-provenance.json` is the canonical record for the 3 CC BY 2.0 licensed theme-default photographs: source page and original image URL, creator, location, source dimensions and checksum, license, modification, output path/dimensions/checksum, and theme association. `profiles/themes/wallpaper-collection.json` is the catalogue of record for all shipped files in `assets/wallpapers/` (content-derived kebab-case ID, curated-source filename + SHA-256, category, `reviewStatus`, license, attribution/sourceHint, and reviewNotes). Files live under `assets/wallpapers/<category>/` and stage 1:1 to `/usr/share/hornero/wallpapers/<category>/`; attribution and license records are installed under `/usr/share/licenses/hornero-config/WALLPAPER-CREDITS.md` and `/usr/share/hornero/wallpapers/` (`wallpaper-provenance.json` + `wallpaper-collection.json`).

The licensed-tier sources are Wikimedia Commons files under CC BY 2.0. Per-photo details are documented in [WALLPAPER-CREDITS.md](../profiles/themes/WALLPAPER-CREDITS.md). Recheck the source page before changing a file or license. Files outside the licensed tier must never be described as permitted for redistribution.

## Reproducing the derivatives

Original masters are intentionally not checked into Git. Fetch each original from its recorded `originalImageSource`, then verify the `originalSha256` from `wallpaper-provenance.json` before processing. A master is rejected if its checksum differs. The production recipe is:

1. Decode the recorded original JPEG without applying generative edits.
2. Apply the crop documented in its provenance record to a 16:9 composition. The crop is selected to preserve the visual subject and its negative space.
3. Resize to 2560×1440 with Pillow LANCZOS, convert to RGB, and write JPEG quality 88 with optimization enabled.
4. Verify dimensions and the processed SHA-256 recorded in the manifest.

This yields 2560×1440 derivatives for the licensed tier. Website previews are separate smaller files derived from these packaged derivatives; the website never needs to serve original masters. Run `python3 scripts/validate-wallpapers.py` after changing the manifest, images, or theme references. The validation checks paths, IDs, sizes, checksums, theme references, and license/attribution fields. `scripts/materialize.sh --dest <temporary-home>` checks the package-only mapping without writing to a real user home.

## License provenance & size budget audit

Use `scripts/validate-wallpapers.py --audit-licenses` (and `--json` for machine-readable output) to inspect the split across review statuses (`verified`, `ai-generated`, `pending-review`) and first-party MIT procedural SVG wallpapers with exact byte totals:

- **Verified licensed tier**: 4 photographs (3 CC BY 2.0 theme defaults + 1 CC BY-SA 4.0 Wikimedia aerial photo, `3.17 MiB` / `3,319,476 B`).
- **AI-generated tier**: 13 assets (`9.31 MiB` / `9,763,299 B`) with explicit `sourceHint` and `reviewNotes`.
- **Pending-review tier**: 32 curated assets (`16.97 MiB` / `17,789,693 B`) tracked explicitly in `wallpaper-collection.json` and `WALLPAPER-CREDITS.md` for follow-up clearance or replacement.
- **First-party procedural originals**: 5 MIT SVG wallpapers in `assets/brand/wallpaper/`.

By default `scripts/validate-wallpapers.py` requires an explicit `reviewStatus` on every entry, approved redistributable licenses + attribution on `verified` entries, explicit `sourceHint` + `reviewNotes` on `ai-generated` and `pending-review` entries, and enforces size budgets (`<= 2 MiB` static rasters, `<= 5 MiB` animated GIFs). Flags `--max-unverified-bytes N` and `--max-file-bytes N` remain available for stricter overrides.

## Collection audit

`profiles/themes/dotfiles-wallpaper-audit.json` records every wallpaper file found under the pinned dotfiles media root, including file path, commit, dimensions, format, checksum, folder/theme association, provenance classification and Hornero redistribution status. Five regional images explicitly documented as generated and one stylized image with unverified provenance were replaced in the product catalog. Other optional non-Argentina illustrations and uncertain images remain untouched in dotfiles; they are neither promoted nor bundled by HorneroOS/config. Text files with `.png` names are identified as placeholders, not images.

The organization-wide scope review distinguishes wallpaper media from greeter scenes, desktop/QA screenshots, website previews, brand marks, and conceptual artwork. Those related visuals are not product wallpapers and are not classified by style alone. New files in those categories are documented in the website asset manifest and their owning repository.
