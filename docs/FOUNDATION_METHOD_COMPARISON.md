# Foundation Method Comparison

Evaluation of six methods for building **GeniusROS** on **Ubuntu 26.04 LTS (`resolute`)**:

| Criterion | `debootstrap` | `mmdebstrap` | Ubuntu `livecd-rootfs` | Debian `live-build` (Ubuntu compat) | Ubuntu Base Rootfs | Desktop ISO Remaster |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Ubuntu 26.04 Compat** | Native | Native | Native (Canonical official) | Partial (requires Ubuntu hooks) | Native (minimal tarball) | Native |
| **Build Complexity** | Low–Medium | Low–Medium | High (Launchpad/CPC-oriented) | Medium–High | Low (manual chroot setup) | Low (but brittle) |
| **Reproducibility** | High (with pinned APT) | Very High (fast, deterministic) | High (complex setup) | Medium | Medium | Low (inherits bloat) |
| **Peak Storage** | ~8–12 GB | ~6–10 GB | ~15–25 GB | ~10–15 GB | ~8–12 GB | ~18–25 GB |
| **Live Session Support** | Manual (`casper` + `squashfs`) | Manual (`casper` + `squashfs`) | Built-in | Built-in (`live-boot` / `casper`) | Manual | Built-in |
| **Installer Compat** | Calamares / Subiquity | Calamares / Subiquity | Subiquity / Desktop Bootstrap | Calamares | Manual | Desktop Bootstrap |
| **UEFI & BIOS Support** | `grub-efi-amd64` + `grub-pc` | `grub-efi-amd64` + `grub-pc` | Built-in | Built-in | Manual | Built-in |
| **Secure Boot** | Supported (`shim-signed`, `grub-efi-amd64-signed`) | Supported (`shim-signed`, `grub-efi-amd64-signed`) | Built-in | Manual | Manual | Built-in |
| **Hardware Compat** | Full (via `linux-generic` + `linux-firmware`) | Full (via `linux-generic` + `linux-firmware`) | Full | Full | Full | Full |
| **Maintenance** | Low | Low | High | Medium | Medium | High (re-stripping bloat) |
| **Est. ISO Size** | ~2.2–2.8 GB | ~2.2–2.8 GB | ~3.5–6.1 GB | ~2.5–3.2 GB | ~2.2–2.8 GB | ~4.5–6.1 GB |

## Selected Method: `mmdebstrap` (with `debootstrap` fallback) + `casper` + `xorriso`

**Evidence-based rationale:**
1. **Fits 32 GB disk / 5.3 GiB RAM constraint:** Peak disk ~8–10 GB vs ~18–25 GB for ISO remastering.
2. **Clean minimal base:** Starts from `resolute` `minbase` and installs only `REQUIRED` + `RECOMMENDED` packages from `manifests/minimal-packages.json`.
3. **Deterministic & reproducible:** `mmdebstrap` supports `SOURCE_DATE_EPOCH` and clean chroot generation without host contamination.
4. **Full hardware & Secure Boot support:** Installs signed Ubuntu kernel, `shim-signed`, `grub-efi-amd64-signed`, and `linux-firmware` directly from Ubuntu `resolute`.
