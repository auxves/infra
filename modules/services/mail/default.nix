{ ... }:
let
  notifyDomain = "notify.auxves.dev";
in
{
  flake.dns.records = {
    ${notifyDomain} = [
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

    "purelymail1._domainkey.${notifyDomain}" = [{
      type = "CNAME";
      value = "key1.dkimroot.purelymail.com.";
    }];

    "purelymail2._domainkey.${notifyDomain}" = [{
      type = "CNAME";
      value = "key2.dkimroot.purelymail.com.";
    }];

    "purelymail3._domainkey.${notifyDomain}" = [{
      type = "CNAME";
      value = "key3.dkimroot.purelymail.com.";
    }];

    "_dmarc.${notifyDomain}" = [{
      type = "CNAME";
      value = "dmarcroot.purelymail.com.";
    }];
  };
}
