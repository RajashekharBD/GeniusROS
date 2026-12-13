# Trademark Compliance

## Authoritative References
- **Canonical / Ubuntu:** Ubuntu Intellectual Property Rights Policy (<https://ubuntu.com/legal/intellectual-property-policy>)
- **GNOME:** GNOME Trademark Guidelines (<https://foundation.gnome.org/licensing/>)
- **GNU / Linux:** GNU Project & Linux Mark Institute guidelines.

## GeniusROS Compliance Rules
1. **Rebranding:** Replace Ubuntu logos, Plymouth splash, GRUB branding, and `/etc/os-release` identity with **GeniusROS** branding.
2. **Attribution:** Preserve `ID_LIKE="ubuntu debian"` in `/etc/os-release` and all upstream copyright notices in `debian/copyright`.
3. **No Implied Endorsement:** Use `+geniusros<N>` version suffixes on modified packages and clearly state GeniusROS is an independent derivative of Ubuntu 26.04 LTS, not endorsed by Canonical Ltd. or the GNOME Foundation.
4. **Package Naming:** Custom packages use `geniusros-*` naming; modified upstream packages retain their Debian source name with `+geniusros<N>` versioning.
