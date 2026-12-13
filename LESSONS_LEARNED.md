# Lessons Learned (`MyOS-Legacy`)

Key architectural mistakes and insights observed during the read-only audit of `MyOS-Legacy`:

1. **Duplicate / Redundant Components**
   - Shipped `rajos-dock@rajos.local` alongside `gnome-shell-ubuntu-extensions` (which already bundled `ubuntu-dock@ubuntu.com`), requiring GSchema overrides to disable the duplicate dock.
   - Built multiple separate `rajos-*` / `geniusros-*` extensions for styling (panel, quick settings, notifications) that could be consolidated or handled more cleanly.
2. **Inconsistent Naming**
   - Mixed `rajos-*` and `geniusros-*` namespaces across extensions, schemas, and scripts.
3. **Uncommitted / Untracked Artifacts in Root**
   - Large debug logs (`launcher-debug*.log`), ad-hoc files (`bash`), and source tarballs accumulated in the workspace.
4. **Late Consolidation**
   - Architectural consolidation (e.g., `NATIVE_INTEGRATION_REPORT.md` Step 24) was attempted after building many separate components, rather than designing minimal upstream-first integration from the start.
5. **ISO & Packaging Coupling**
   - Tightly coupled build scripts (`build-packages.sh`, `build-iso.sh`) with hardcoded paths and late-stage workarounds instead of clean, modular, reproducible Debian packaging from day one.
