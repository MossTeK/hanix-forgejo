{ config, lib, pkgs, ... }:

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
    secretKeyFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/secrets/forgejo-secret-key";
      description = "SOPS-rendered Forgejo security key.";
    };
    internalTokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/secrets/forgejo-internal-token";
      description = "SOPS-rendered Forgejo internal token.";
    };
    jwtSecretFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/secrets/forgejo-jwt-secret";
      description = "SOPS-rendered Forgejo OAuth2 JWT secret.";
    };
    sshPort = lib.mkOption {
      type = lib.types.port;
      default = 2222;
      description = "Private Forgejo SSH listener port.";
    };
    interface = lib.mkOption {
      type = lib.types.str;
      default = "eth0";
      description = "Private network interface allowed to reach Forgejo.";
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

    systemd.services.forgejo-secret-import = {
      description = "Install preserved Forgejo keys from SOPS into its private state";
      after = [ "sops-install-secrets.service" ];
      requires = [ "sops-install-secrets.service" ];
      before = [ "forgejo-secrets.service" ];
      serviceConfig = {
        Type = "oneshot";
        User = "root";
        Group = "root";
        UMask = "0077";
        ReadWritePaths = [ settings.dataPath ];
        RequiresMountsFor = [ settings.dataPath ];
        RemainAfterExit = true;
      };
      path = [ pkgs.coreutils ];
      script = ''
        install -d -m 0700 -o forgejo -g forgejo ${settings.dataPath}/custom/conf
        install -m 0600 -o forgejo -g forgejo ${settings.secretKeyFile} ${settings.dataPath}/custom/conf/secret_key
        install -m 0600 -o forgejo -g forgejo ${settings.internalTokenFile} ${settings.dataPath}/custom/conf/internal_token
        install -m 0600 -o forgejo -g forgejo ${settings.jwtSecretFile} ${settings.dataPath}/custom/conf/oauth2_jwt_secret
      '';
    };
    systemd.services.forgejo-secrets = {
      after = [ "sops-install-secrets.service" "forgejo-secret-import.service" ];
      requires = [ "sops-install-secrets.service" "forgejo-secret-import.service" ];
    };
    systemd.services.forgejo = {
      after = [ "sops-install-secrets.service" "forgejo-secret-import.service" ];
      requires = [ "sops-install-secrets.service" "forgejo-secret-import.service" ];
    };
    networking.firewall.interfaces.${settings.interface}.allowedTCPPorts = [ settings.port settings.sshPort ];
    systemd.services.forgejo.wantedBy = lib.mkForce [ ];
    systemd.services.forgejo-secret-import.wantedBy = lib.mkForce [ ];
  };
}
