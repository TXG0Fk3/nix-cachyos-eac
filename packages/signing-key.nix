{
  stdenvNoCC,
  lib,
  zstd,
  version,
  src,
}:

stdenvNoCC.mkDerivation {
  pname = "cachyos-eac-signing-key";
  inherit version src;

  nativeBuildInputs = [ zstd ];

  dontUnpack = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    tar --zstd -xf "$src" -C "$out" --strip-components=3 \
      usr/share/cachyos-eac/cachyos-eac-ca.der \
      usr/share/cachyos-eac/cachyos-eac-ca.crt

    runHook postInstall
  '';

  meta = {
    description = "CachyOS Easy Anti-Cheat CA certificate in DER and PEM formats";
    platforms = [ "x86_64-linux" ];
  };
}
