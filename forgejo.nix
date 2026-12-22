{ config, lib, ... }:

let
  settings = config.services.hanix.hanixapp.forgejo;
in {
  options.services.hanix.hanixapp.forgejo = {
    package = lib.mkOption {
      type = lib.types.package;
      default = null;
    };
    dataPath = lib.mkOption {
      type = lib.types.str;
      default = "/srv/hanix/apps/forgejo";
      description = "ZFS-backed Forgejo repository and attachment path.";
    };
    databaseHost = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Private PostgreSQL endpoint supplied by the fleet.";
    };
    databasePasswordFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/secrets/forgejo-postgresql";
      description = "SOPS-rendered password file for the restricted database role.";
    };
    sshPort = lib.mkOption {
      type = lib.types.port;
      default = 2222;
      description = "Private Forgejo SSH listener port.";
    };
  };

  config = lib.mkIf settings.enabled {
    assertions = [
      {
        assertion = settings.package != null;
        message = "enabled HaNix Forgejo app requires its pinned package";
      }
      {
        assertion = builtins.elem settings.dataPath settings.storage;
        message = "Forgejo data must use its declared fleet storage path";
      }
      {
        assertion = settings.databasePasswordFile != "";
        message = "Forgejo requires a SOPS-provided PostgreSQL password file";
      }
    ];

    services.forgejo = {
      enable = true;
      package = settings.package;
      stateDir = settings.dataPath;
      database = {
        type = "postgres";
        host = settings.databaseHost;
        port = 5432;
        name = "forgejo";
        user = "forgejo";
        createDatabase = false;
        passwordFile = settings.databasePasswordFile;
      };
      settings = {
        server = {
          DOMAIN = settings.web.domain;
          ROOT_URL = "https://${settings.web.domain}/";
          HTTP_ADDR = "0.0.0.0";
          HTTP_PORT = settings.port;
          START_SSH_SERVER = true;
          SSH_DOMAIN = settings.web.domain;
          SSH_PORT = settings.sshPort;
          SSH_LISTEN_PORT = settings.sshPort;
        };
        service.DISABLE_REGISTRATION = true;
        webhook.ALLOWED_HOST_LIST = "external";
      };
    };

    networking.firewall.interfaces.eth0.allowedTCPPorts = [ settings.port settings.sshPort ];
    systemd.services.forgejo.wantedBy = lib.mkForce [ ];
  };
}
