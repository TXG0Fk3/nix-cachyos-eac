{
  stdenv,
  lib,
  autoPatchelfHook,
  systemdLibs,
  version,
  src,
}:

stdenv.mkDerivation {
  pname = "easyanticheat-eos-service";
  inherit version src;

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    systemdLibs
    stdenv.cc.cc.lib
  ];

  dontUnpack = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 "$src" "$out/bin/easyanticheat_eos"

    runHook postInstall
  '';

  meta = {
    description = "Easy Anti-Cheat (EOS) Linux v2 on-demand systemd helper service";
    homepage = "https://easy.ac";
    license = lib.licenses.unfreeRedistributable;
    platforms = [ "x86_64-linux" ];
    mainProgram = "easyanticheat_eos";
  };
}
