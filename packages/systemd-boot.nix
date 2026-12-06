{
  stdenvNoCC,
  lib,
  zstd,
  version,
  src,
}:

stdenvNoCC.mkDerivation {
  pname = "systemd-boot-cachyos-signed";
  inherit version src;

  nativeBuildInputs = [ zstd ];

  # Keep PE/Authenticode signature untouched
  dontUnpack = true;
  dontFixup = true;
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    tar --zstd -xf "$src" -C "$out" --strip-components=5 \
      usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed
    mv "$out/systemd-bootx64.efi.signed" "$out/systemd-bootx64.efi"

    runHook postInstall
  '';

  meta = {
    description = "Pre-signed CachyOS systemd-boot EFI binary for Easy Anti-Cheat";
    license = lib.licenses.lgpl21Plus;
    platforms = [ "x86_64-linux" ];
  };
}
