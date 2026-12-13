# GeniusROS License Compliance

## Principles
1. **Upstream License Preservation:** All original `COPYING`, `LICENSE`, and `debian/copyright` files in upstream sources (e.g., GPL-2.0-or-later, GPL-3.0-or-later) are preserved intact.
2. **Corresponding Source:** Any modified GPL/LGPL Debian packages must have corresponding source packages (`.dsc`, `.tar.*`, and tracked patches in `patches/`) generated and distributable.
3. **No Bundled Proprietary Binaries:** Proprietary drivers or firmware are never bundled in Git or GeniusROS `.deb` packages; optional hardware support is declared via `Recommends:` / `Suggests:` pointing to standard Ubuntu repositories.
4. **Trademark & Attribution:** Ubuntu/Canonical and GNOME attributions are preserved (`ID_LIKE="ubuntu debian"`), and GeniusROS packages use distinct version suffixes (`+geniusros<N>`) without implying upstream endorsement.
