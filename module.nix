{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.easyanticheat-eos;
  defaultPkg = (import ./default.nix { inherit pkgs; }).easyanticheat-eos-service;
in
{
  options.services.easyanticheat-eos = {
    enable = lib.mkEnableOption "Easy Anti-Cheat (EOS) Linux v2 on-demand systemd service";

    package = lib.mkOption {
      type = lib.types.package;
      default = defaultPkg;
      defaultText = lib.literalExpression "pkgs.cachyosEac.easyanticheat-eos-service";
      description = "Package providing the easyanticheat_eos binary.";
    };

    authorizedUsers = lib.mkOption {
      type = lib.types.listOf lib.types.int;
      default = [ 1000 ];
      example = [ 1000 ];
      description = "UIDs authorized to communicate with the Easy Anti-Cheat EOS service.";
    };

    requireLockdown = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Only activate easyanticheat_eos.socket when booted with lockdown=integrity.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.tmpfiles.rules = [
      "d /var/lib/easyanticheat_eos 0755 root root -"
      "d /var/lib/easyanticheat_eos/authorizedusers 0755 root root -"
    ]
    ++ map (
      uid: "f /var/lib/easyanticheat_eos/authorizedusers/${toString uid} 0644 root root -"
    ) cfg.authorizedUsers;

    systemd.sockets.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services) - starts the anti-cheat service when a protected game launches";
      documentation = [ "https://easy.ac" ];
      wantedBy = [ "sockets.target" ];
      unitConfig = lib.mkIf cfg.requireLockdown {
        ConditionKernelCommandLine = "lockdown=integrity";
      };
      socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
    };

    systemd.services.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services)";
      documentation = [ "https://easy.ac" ];
      requires = [ "easyanticheat_eos.socket" ];
      unitConfig = {
        StartLimitIntervalSec = 10;
        StartLimitBurst = 20;
      };
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/easyanticheat_eos";
        Type = "notify";
        NotifyAccess = "main";
        NonBlocking = true;
        TimeoutStartSec = 10;
        Environment = "EAC_MODE_SERVICE=1";
      };
    };
  };
}
