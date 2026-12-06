{
  description = "Pre-signed CachyOS Easy Anti-Cheat (Linux v2) kernel, bootloader, signing key, and EOS helper service for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      all = import ./default.nix { inherit pkgs; };

      updateApp = pkgs.writeShellApplication {
        name = "update-cachyos-eac";
        runtimeInputs = with pkgs; [
          binutils
          python3
          zstd
        ];
        text = ''
          exec python3 ${./scripts/update.py} "$@"
        '';
      };
    in
    {
      packages.${system} = {
        default = all.linux-cachyos-eac;
        inherit (all)
          linux-cachyos-eac
          systemd-boot-cachyos-signed
          cachyos-eac-signing-key
          easyanticheat-eos-service
          ;
      };

      legacyPackages.${system} = all;

      overlays.default = final: _prev: {
        cachyosEac = import ./default.nix { pkgs = final; };
      };

      nixosModules = {
        default = ./module.nix;
        service = ./module.nix;
      };

      apps.${system}.update = {
        type = "app";
        program = "${updateApp}/bin/update-cachyos-eac";
      };

      formatter.${system} = pkgs.nixfmt;
    };
}
