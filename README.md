# nix-cachyos-eac

Self-updating Nix flake packaging the **CachyOS Easy Anti-Cheat (Linux v2)** stack (`x86_64-linux` only), maintained specifically for [`TXG0Fk3/NixOS-Config`](https://github.com/TXG0Fk3/NixOS-Config).

Unlike generic kernel flakes, this repository tracks only what Easy Anti-Cheat Linux v2 needs, pulls the `x86_64-v3` EAC kernel builds from CachyOS (`cdn77.cachyos.org` with `mirror.cachyos.org` fallback), keeps every cryptographic signature untouched, and includes Epic Games' `easyanticheat_eos` helper service.

## Include

| Output | Description | Source |
|---|---|---|
| `linux-cachyos-eac` | Pre-signed CachyOS EAC kernel (`out`, `dev`, `modules`) with `depmod` and `modules.cer` | `x86_64_v3/cachyos-v3` |
| `linuxPackages-cachyos-eac` | Kernel package set (`pkgs.linuxPackagesFor linux-cachyos-eac`) under `legacyPackages` / `overlays.default` | `x86_64_v3/cachyos-v3` |
| `systemd-boot-cachyos-signed` | Pre-signed `systemd-bootx64.efi` trusted by CachyOS EAC CA | `x86_64/cachyos` |
| `cachyos-eac-signing-key` | `cachyos-eac-ca.der` and `cachyos-eac-ca.crt` | `x86_64/cachyos` |
| `easyanticheat-eos-service` | Auto-patched `easyanticheat_eos` daemon binary from Epic CDN | `easyanticheat_eos_setup` |
| `nixosModules.default` | Reusable `services.easyanticheat-eos` module (socket + service + `authorizedusers`) | Local |

Kernel, headers, and signed `systemd-boot` derivations disable unpacking/fixup/stripping/patchelf so upstream PE Authenticode and module signatures remain intact.

## Usage

1. Add the flake input and follow your system `nixpkgs`:

```nix
inputs.nix-cachyos-eac = {
  url = "github:TXG0Fk3/nix-cachyos-eac";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

2. Apply `overlays.default` to expose `pkgs.cachyosEac`:

```nix
nixpkgs.overlays = [
  inputs.nix-cachyos-eac.overlays.default
];
```

3. Use `pkgs.cachyosEac` in your host/child boot setup (for example via `extendModules` so the main Lanzaboote boot chain stays untouched):

```nix
boot.kernelPackages = lib.mkForce pkgs.cachyosEac.linuxPackages-cachyos-eac;
# Kernel bzImage:       ${pkgs.cachyosEac.linux-cachyos-eac}/bzImage
# Signed systemd-boot:  ${pkgs.cachyosEac.systemd-boot-cachyos-signed}/systemd-bootx64.efi
# CA cert (DER / PEM):  ${pkgs.cachyosEac.cachyos-eac-signing-key}/cachyos-eac-ca.{der,crt}
```

4. Optionally import the service module (either standalone or through your host EAC module):

```nix
imports = [ inputs.nix-cachyos-eac.nixosModules.default ];

services.easyanticheat-eos = {
  enable = true;
  authorizedUsers = [ 1000 ];
  requireLockdown = true; # Only listen when booted with lockdown=integrity
};
```

## Updating

`version.json` pins versions, download URLs, and SRI hashes for all artifacts.

- **Locally:** run `nix run .#update` (downloads repo DBs + Epic installer, parses `.note.eac.version`, updates `version.json`).
- **Automatically (CI):** [`.github/workflows/update.yml`](.github/workflows/update.yml) runs twice a day via GitHub Actions, verifies `nix flake check` and all package builds before committing, and updates `flake.lock` weekly.
