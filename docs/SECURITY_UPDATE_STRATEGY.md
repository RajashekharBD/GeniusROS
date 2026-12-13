# Security Update Strategy

1. **Unmodified Packages:** Kernel, Mutter, Nautilus, GTK, Mesa, PipeWire, NetworkManager, APT, and DPKG receive standard Ubuntu `resolute-security` and `resolute-updates` automatically.
2. **Patched Upstream Packages (`+geniusros<N>`):**
   - Use a **package-specific** APT pinning and update policy (not blanket repository pinning) so only explicitly modified GeniusROS packages are pinned, while all other packages receive standard Ubuntu updates.
   - Automated/periodic checks compare Ubuntu `resolute-security` versions against pinned versions.
   - When an upstream security update lands: fetch new `apt-get source`, re-apply `patches/<pkg>/` via `quilt`, bump `+geniusros<N>`, rebuild `.deb`s, test in VirtualBox, and publish to the signed GeniusROS APT repo.
3. **Rollback:** Previous `.deb` versions remain in the APT repo pool for immediate `apt install <pkg>=<prev_version>` rollback.
