{
  stdenv,
  stdenvNoCC,
  lib,
  zstd,
  kmod,
  linux,
  version,
  src,
  headerSrc,
  modDirVersionSuffix ? "-cachyos-eac",
  ...
}:

let
  modDirVersion = "${version}${modDirVersionSuffix}";
in
stdenvNoCC.mkDerivation {
  pname = "linux-cachyos-eac";
  inherit version src;

  outputs = [
    "out"
    "dev"
    "modules"
  ];

  nativeBuildInputs = [
    zstd
    kmod
  ];

  # Preserve kernel and module cryptographic signatures intact
  dontUnpack = true;
  dontFixup = true;
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out" "$modules/lib" "$dev/lib"
    tar --zstd -xf "$src" -C "$modules/lib" --strip-components=2 usr/lib/modules
    rm -f "$modules/lib/modules/${modDirVersion}/pkgbase"
    mv "$modules/lib/modules/${modDirVersion}/vmlinuz" "$out/bzImage"

    tar --zstd -xf "${headerSrc}" -C "$dev/lib" --strip-components=2 usr/lib/modules
    if [ -e "$dev/lib/modules/${modDirVersion}/build/vmlinux" ]; then
      ln -sf "$dev/lib/modules/${modDirVersion}/build/vmlinux" "$dev/vmlinux"
    fi

    depmod -b "$modules" "${modDirVersion}"
    # EAC rejects modules without a companion .cer file; an empty marker suffices
    touch "$modules/lib/modules/${modDirVersion}/modules.cer"

    runHook postInstall
  '';

  passthru = rec {
    inherit version modDirVersion stdenv;
    inherit (linux)
      config
      configfile
      commonStructuredConfig
      structuredExtraConfig
      ;

    kernelPatches = [ ];
    target = "bzImage";
    buildDTBs = false;
    moduleBuildDependencies = [ ];
    commonMakeFlags = [ ];
    extraMakeFlags = [ ];
    withRust = false;
    isLTS = false;
    isZen = false;
    installTargetFor = "install";

    baseVersion = lib.head (lib.splitString "-" version);
    kernelOlder = lib.versionOlder baseVersion;
    kernelAtLeast = lib.versionAtLeast baseVersion;

    features = {
      efiBootStub = true;
      netfilterRPFilter = true;
      ia32Emulation = true;
    };
  };

  meta = {
    description = "Pre-signed CachyOS Easy Anti-Cheat (Linux v2) kernel (x86_64-v3)";
    homepage = "https://github.com/CachyOS/linux-cachyos";
    license = lib.licenses.gpl2Only;
    platforms = [ "x86_64-linux" ];
  };
}
