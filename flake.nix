{
  description = "Forgejo as an independent HaNix application";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      package = pkgs.forgejo;
    in {
      packages.${system}.default = package;
      nixosModules.default = ./forgejo.nix;
      hanixApps.forgejo = {
        schemaVersion = 1;
        appId = "hanix.forgejo";
        instanceId = "forgejo";
        title = "Forgejo";
        description = "Git hosting and repository collaboration.";
        sourceRevision = if self ? rev then self.rev else if self ? dirtyRev then self.dirtyRev else "uncommitted";
        version = package.version;
        systems = [ system ];
        capabilities = { web = true; sso = true; storage = true; vip = true; };
        module = self.nixosModules.default;
        inherit package;
        units = [ "forgejo-secrets.service" "forgejo.service" ];
        mainUnit = "forgejo.service";
        port = 3000;
        readiness = "http";
        readinessPath = "/api/healthz";
        startupTimeout = 240;
        shutdownTimeout = 90;
        resources = { cpuShares = 100; memoryBytes = 536870912; };
        dependencies = [ "postgresql" ];
        storage = [ "/srv/hanix/apps/forgejo" ];
      };
      checks.${system}.application = pkgs.runCommand "hanix-forgejo-contract" { } ''
        test -e ${package}/bin/forgejo
        test '${package.version}' = 17.0.3
        test -f ${./forgejo.nix}
        touch "$out"
      '';
    };
}
