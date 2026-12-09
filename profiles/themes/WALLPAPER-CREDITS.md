# Hornero photo wallpaper credits

The three photographs below are the licensed survivors of the 2026-11-19 owner curation (genuine photographs captured in Argentina). They are cropped and resized versions of the source images; no generative image content has been added. Each image remains subject to its own license. The metadata and source-image hashes are installed in `/usr/share/hornero/wallpapers/wallpaper-provenance.json`.

| Hornero theme | Photograph | Photographer | Location | License | Source |
| --- | --- | --- | --- | --- | --- |
| Buenos Aires Nocturno | Buenos Aires at night | Luis Argerich | Puerto Madero, Buenos Aires | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Buenos_Aires_at_night.jpg) · [Flickr original](https://www.flickr.com/photos/lrargerich/3611094335/) |
| Fin del Mundo | Beagle Channel -m | RAYANDBEE | Beagle Channel, Tierra del Fuego | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Beagle_Channel_-m.jpg) · [Flickr original](https://www.flickr.com/photos/rayandbee/5409641113/) |
| Sierras | Quebrada del Condorito panorama | Kevin Jones | Quebrada del Condorito National Park, Córdoba | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Quebrada_del_Condorito_panorama.jpg) |

The CC BY images are attributed above; their attribution, source, license and modification details are available in the machine-readable provenance file. See [WALLPAPERS.md](../../docs/WALLPAPERS.md) for the reproducible crop and resize workflow.

## Shipped wallpaper inventory (verified licenses only)

All shipped wallpapers carry a verified redistributable license:

- **Verified photographs (3 files, CC BY 2.0):** catalogued in `wallpaper-collection.json` and `wallpaper-provenance.json` with per-file SHA-256 checksums, source URLs, and full photographer attribution under `assets/wallpapers/<wallpaperDir>/`.
- **First-party procedural originals (2 SVG files, MIT):** `assets/brand/wallpaper/hornero-signal-night.svg` and `assets/brand/wallpaper/hornero-signal-day.svg`, rendered at package/materialization time.

No unverified-license (`"license": "unknown"`) wallpapers are shipped (removed in `HorneroOS/config#182`).
