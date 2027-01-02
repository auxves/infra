{ ... }: {
  flake.modules.nixos.tide = { config, ... }:
    let
      cfg = config.apps.pocket-id;
    in
    {
      sops.secrets."pocket-id/env" = { };

      apps.pocket-id = {
        volumes = {
          data = { type = "zfs"; acls = [ "u:65532:rwx" ]; };
        };

        containers = {
          pocket-id = {
            image = "ghcr.io/pocket-id/pocket-id:v3.6.0@sha256:ac9641f9d6edf9f98f02aa946706206fea63ffe18e8d7c05fe142c8f03b9de21";

            volumes = [
              "${cfg.volumes.data.path}:/app/data"
            ];

            environment = {
              APP_URL = "https://${cfg.ingresses.app.domain}";
              TRUST_PROXY = "true";
            };

            environmentFiles = [ config.sops.secrets."pocket-id/env".path ];
          };
        };

        ingresses = {
          app = {
            type = "public";
            domain = "id.auxves.dev";
            container = "pocket-id";
            port = 1411;
          };
        };
      };

      monitoring.checks = [{
        name = "pocket-id";
        group = "services";
        url = "https://${cfg.ingresses.app.domain}";
        interval = "1m";
        alerts = [{ type = "discord"; }];
        conditions = [
          "[STATUS] == 200"
        ];
      }];
    };

  # Email records
  flake.dns.records = {
    "id.auxves.dev" = [
      {
        type = "TXT";
        values = [
          "purelymail_ownership_proof=ef9aed4ebcafe015df8d7d38415760ea03defebfa73d3ffc742e844dbb057e19de99007f4563392445c9816635b3518b7a3874636968119663d4c8700bdde5d9"
          "v=spf1 include:_spf.purelymail.com -all"
        ];
      }
      {
        type = "MX";
        value = {
          exchange = "mailserver.purelymail.com.";
          preference = 50;
        };
      }
    ];

    "purelymail1._domainkey.id.auxves.dev" = [{
      type = "CNAME";
      value = "key1.dkimroot.purelymail.com.";
    }];

    "purelymail2._domainkey.id.auxves.dev" = [{
      type = "CNAME";
      value = "key2.dkimroot.purelymail.com.";
    }];

    "purelymail3._domainkey.id.auxves.dev" = [{
      type = "CNAME";
      value = "key3.dkimroot.purelymail.com.";
    }];

    "_dmarc.id.auxves.dev" = [{
      type = "CNAME";
      value = "dmarcroot.purelymail.com.";
    }];
  };
}
