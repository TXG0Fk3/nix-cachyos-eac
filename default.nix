{ pkgs }:

let
  versions = pkgs.lib.importJSON ./version.json;

  fetchPkg =
    name:
    let
      info = versions.${name};
    in
    pkgs.fetchurl {
      urls = info.urls or [ info.url ];
      inherit (info) hash;
    };
in
rec {
  linux-cachyos-eac = pkgs.callPackage ./packages/kernel.nix {
    version = versions.linux-cachyos-eac.version;
    src = fetchPkg "linux-cachyos-eac";
    headerSrc = fetchPkg "linux-cachyos-eac-headers";
  };

  linuxPackages-cachyos-eac = pkgs.linuxPackagesFor linux-cachyos-eac;

  systemd-boot-cachyos-signed = pkgs.callPackage ./packages/systemd-boot.nix {
    version = versions.systemd-boot-cachyos-signed.version;
    src = fetchPkg "systemd-boot-cachyos-signed";
  };

  cachyos-eac-signing-key = pkgs.callPackage ./packages/signing-key.nix {
    version = versions.cachyos-eac-signing-key.version;
    src = fetchPkg "cachyos-eac-signing-key";
  };

  easyanticheat-eos-service = pkgs.callPackage ./packages/eac-service.nix {
    version = versions.easyanticheat-eos-service.version;
    src = fetchPkg "easyanticheat-eos-service";
  };
}
