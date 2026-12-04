{
  inputs,
  lib,
  pkgs,
  config,
  agenix,
  ...
}:
{

  imports = [
    ./fail2ban.nix
  ];

  # Stuff thats should be present on all hosts

  environment.systemPackages = (
    with pkgs;
    [
      git
      nixd
      nixfmt
      dig
      helix
      lazygit
      agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
    ]
  );

  time.timeZone = lib.mkDefault "Europe/Berlin";

  # Configure ACME appropriately for all servers
  security.acme.acceptTerms = true;
  security.acme.defaults = {
    email = "felix.plamper@tuta.io";
    keyType = "ec384";
    dnsResolver = "1.1.1.1:53";
    dnsProvider = "cloudflare";
    environmentFile = config.age.secrets."cloudflare-token".path;
    extraLegoFlags = [ "--dns.propagation-wait=120s" ]; # Dns Propagation check does not work
  };

  # All servers have default nginx set
  services.nginx = {
    recommendedProxySettings = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedTlsSettings = true;
    # Override recommendedTlsSettings Groups to drop ECC P-256
    commonHttpConfig = ''
      ssl_conf_command Groups "X25519MLKEM768:X25519:P-384";
    '';
    statusPage = true;
    serverTokens = false;
    enable = true;

    # Reject unknown SNI / direct-IP traffic without leaking internal TLS certs
    virtualHosts."_" = {
      default = true;
      rejectSSL = true;
      locations."/".return = "444";
    };
  };

  # Disable NIST P-256 algorithms in OpenSSH server and client
  # (hostKeys and KexAlgorithms already exclude P-256 by NixOS default)
  services.openssh.settings = {
    HostKeyAlgorithms = "-*nistp256*";
    PubkeyAcceptedAlgorithms = "-*nistp256*";
  };
  programs.ssh.extraConfig = ''
    KexAlgorithms -*nistp256*
    HostKeyAlgorithms -*nistp256*
    PubkeyAcceptedAlgorithms -*nistp256*
  '';
  # Open nginx firewall Ports
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];

  services.prometheus.exporters.nginx = {
    enable = true;
    scrapeUri = "http://127.0.0.1/nginx_status";
  };

  networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
    9113
    9100
  ];

  # Expose host-level metrics to the monitoring server over the homelab VPN.
  services.prometheus.exporters.node = {
    enable = true;
    enabledCollectors = [
      "systemd"
      "processes"
    ];
  };

  services.tailscale.disableTaildrop = true;

  security.protectKernelImage = true;
  boot.kernel.sysctl = {
    "kernel.unprivileged_bpf_disabled" = 1;
    "kernel.kptr_restrict" = 2;
    "kernel.dmesg_restrict" = 1;
    "kernel.yama.ptrace_scope" = 1;
    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
    "net.ipv4.tcp_syncookies" = 1;
  };

  # Collect systemd journal logs from every host and send them to the Loki instance
  # on nix-nas over the homelab VPN.
  services.alloy.enable = true;
  systemd.services.alloy.serviceConfig = {
    CapabilityBoundingSet = "";
    PrivateDevices = true;
    ProtectHome = true;
    ProtectKernelTunables = true;
    ProtectKernelModules = true;
    ProtectControlGroups = true;
    ProtectKernelLogs = true;
    ProtectProc = "invisible";
    ProcSubset = "pid";
    RemoveIPC = true;
    RestrictNamespaces = true;
    RestrictRealtime = true;
    RestrictSUIDSGID = true;
    # Alloy embeds go-re2 (wazero WASM JIT) and probes bpf() at startup
    LockPersonality = true;
    ProtectClock = true;
    ProtectHostname = true;
    SystemCallArchitectures = "native";
    SystemCallFilter = [
      "@system-service"
      "~@privileged"
    ];
    SystemCallErrorNumber = "EPERM";
  };
  environment.etc."alloy/config.alloy".text = ''
    loki.write "default" {
      endpoint {
        url = "http://${
          if config.networking.hostName == "nix-nas" then "127.0.0.1" else "100.64.0.3"
        }:3030/loki/api/v1/push"
      }
    }

    loki.relabel "journal" {
      forward_to = []
      rule {
        source_labels = ["__journal__systemd_unit"]
        target_label  = "unit"
      }
    }

    loki.source.journal "journal" {
      max_age       = "12h"
      relabel_rules = loki.relabel.journal.rules
      labels = {
        job  = "systemd-journal",
        host = "${config.networking.hostName}",
      }
      forward_to = [loki.write.default.receiver]
    }
  '';

  nix =
    let
      flakeInputs = lib.filterAttrs (_: lib.isType "flake") inputs;
    in
    {
      settings = {
        # Enable flakes and new 'nix' command
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        # Opinionated: disable global registry
        flake-registry = "";
        # Workaround for https://github.com/NixOS/nix/issues/9574
        nix-path = config.nix.nixPath;

        trusted-users = [ "@wheel" ];
      };
      # Opinionated: disable channels
      channel.enable = false;

      # Opinionated: make flake registry and nix path match flake inputs
      registry = lib.mapAttrs (_: flake: { inherit flake; }) flakeInputs;
      nixPath = lib.mapAttrsToList (n: _: "${n}=flake:${n}") flakeInputs;
    };

}
