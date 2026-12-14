{ config, pkgs, ... }:
let
  typstEditorImage = "ghcr.io/fl-grtg/typst-editor:stable";
  noto-cjk-serif = pkgs.fetchzip {
    url = "https://github.com/notofonts/noto-cjk/releases/download/Serif2.003/05_NotoSerifCJKOTF.zip";
    hash = "sha256-yZfDZ3tHIgp/GPLbYJ5GQqS7pThC1kW8lxSv23AFVpQ=";
    stripRoot = false;
  };
  noto-cjk-sans = pkgs.fetchzip {
    url = "https://github.com/notofonts/noto-cjk/releases/download/Sans2.004/04_NotoSansCJK-OTF.zip";
    hash = "sha256-lWhQ5/KNS01sr7m0hmt1kO4jnvLcxN++BP489XlfwAc=";
    stripRoot = false;
  };
  fontVolumes = [
    "${pkgs.geist-font}/share/fonts/opentype:/usr/share/fonts/opentype/geist/:ro"
    "${pkgs.fira-sans}/share/fonts/opentype:/usr/share/fonts/opentype/fira-sans/:ro"
    "${pkgs.fira-math}/share/fonts/opentype:/usr/share/fonts/opentype/fira-math/:ro"
    "${pkgs.newcomputermodern}/share/fonts/opentype/public:/usr/share/fonts/opentype/newcomputermodern/:ro"
    "${pkgs.lmodern}/share/fonts/opentype/public:/usr/share/fonts/opentype/lmodern/:ro"
    "${pkgs.gyre-fonts}/share/fonts/opentype:/usr/share/fonts/opentype/gyre-fonts/:ro"
    "${pkgs.libertinus}/share/fonts/opentype:/usr/share/fonts/opentype/libertinus/:ro"
    "${pkgs.stix-two}/share/fonts/opentype:/usr/share/fonts/opentype/stix-two/:ro"
    "${pkgs.eb-garamond}/share/fonts/opentype:/usr/share/fonts/opentype/eb-garamond/:ro"
    "${pkgs.alegreya}/share/fonts/opentype:/usr/share/fonts/opentype/alegreya/:ro"
    "${pkgs.alegreya-sans}/share/fonts/opentype:/usr/share/fonts/opentype/alegreya-sans/:ro"
    "${pkgs.ibm-plex}/share/fonts/opentype:/usr/share/fonts/opentype/ibm-plex/:ro"
    "${pkgs.source-sans}/share/fonts/opentype:/usr/share/fonts/opentype/source-sans/:ro"
    "${pkgs.source-serif}/share/fonts/opentype:/usr/share/fonts/opentype/source-serif/:ro"
    "${pkgs.source-code-pro}/share/fonts/opentype:/usr/share/fonts/opentype/source-code-pro/:ro"
    "${pkgs.jetbrains-mono}/share/fonts/truetype:/usr/share/fonts/truetype/jetbrains-mono/:ro"
    "${pkgs.fira-code}/share/fonts/truetype:/usr/share/fonts/truetype/fira-code/:ro"
    "${pkgs.open-sans}/share/fonts/truetype:/usr/share/fonts/truetype/open-sans/:ro"
    "${pkgs.lato}/share/fonts/lato:/usr/share/fonts/truetype/lato/:ro"
    "${pkgs.texlivePackages.tex-gyre-math.tex}/fonts/opentype/public/tex-gyre-math:/usr/share/fonts/opentype/tex-gyre-math/:ro"
    "${noto-cjk-sans}/OTF:/usr/share/fonts/opentype/noto-cjk-sans/:ro"
    "${noto-cjk-serif}/OTF:/usr/share/fonts/opentype/noto-cjk-serif/:ro"
    "${pkgs.inter}/share/fonts/truetype:/usr/share/fonts/truetype/inter/:ro"
    "${pkgs.roboto}/share/fonts/truetype:/usr/share/fonts/truetype/roboto/:ro"
    "${pkgs.roboto-serif}/share/fonts/truetype:/usr/share/fonts/truetype/roboto-serif/:ro"
    "${pkgs.corefonts}/share/fonts/truetype:/usr/share/fonts/truetype/corefonts/:ro"
    "${pkgs.vista-fonts}/share/fonts/truetype:/usr/share/fonts/truetype/vista-fonts/:ro"
    "${pkgs.vista-fonts-chs}/share/fonts/truetype:/usr/share/fonts/truetype/vista-fonts-chs/:ro"
    "${pkgs.vista-fonts-cht}/share/fonts/truetype:/usr/share/fonts/truetype/vista-fonts-cht/:ro"
    "${pkgs.liberation_ttf}/share/fonts/truetype:/usr/share/fonts/truetype/liberation/:ro"
    "${pkgs.dejavu_fonts}/share/fonts/truetype:/usr/share/fonts/truetype/dejavu/:ro"
    "${pkgs.noto-fonts}/share/fonts/noto:/usr/share/fonts/noto/:ro"
  ];
in
{
  users.users.podman = {
    isSystemUser = true;
    group = "podman";
    home = "/var/lib/podman";
    createHome = true;
    # Distinct from 995 (already claimed by acme / systemd-oom on nix-nas)
    uid = 960;
    autoSubUidGidRange = true;
    linger = true;
  };

  users.groups.podman = {
    gid = 960;
  };

  age.secrets.muse-env = {
    owner = "podman";
    group = "podman";
  };

  age.secrets.onlyoffice-docker-jwt = {
    owner = "podman";
    group = "podman";
  };

  age.secrets.typst-editor-invite-token = {
    file = ../../../secrets/typst-editor-invite-token.age;
    owner = "podman";
    group = "podman";
  };

  age.secrets.typst-editor-oidc-secret = {
    file = ../../../secrets/typst-editor-oidc-secret.age;
    owner = "podman";
    group = "podman";
  };

  virtualisation.oci-containers.containers.muse = {
    image = "ghcr.io/museofficial/muse";
    podman.user = "podman";
    capabilities.ALL = false;
    extraOptions = [
      "--security-opt=no-new-privileges"
    ];
    volumes = [
      "/var/muse:/data"
    ];
    environmentFiles = [
      config.age.secrets.muse-env.path
    ];
    labels."io.containers.autoupdate" = "registry";
  };

  systemd.tmpfiles.rules = [
    "d /var/muse 0770 podman podman -"
    "Z /var/muse 0770 podman podman -"
    "d /mnt/data-pool/typst 0770 podman podman -"
    "Z /mnt/data-pool/typst 0770 podman podman -"
    "d /var/lib/typst-editor 0750 podman podman -"
    "d /var/lib/typst-editor/compiler-assets 0770 podman podman -"
    "d /var/cache/typst-compiler 0770 podman podman -"
    "d /run/typst-compiler-socket 0700 podman podman -"
  ];

  fonts.fontDir.enable = true;
  fonts.packages = with pkgs; [
    fira-sans
    fira-math
    geist-font
    inter
    roboto
    roboto-serif
    corefonts
    vista-fonts
    vista-fonts-chs
    vista-fonts-cht
    noto-fonts
    newcomputermodern
    lmodern
    gyre-fonts
    libertinus
    stix-two
    eb-garamond
    alegreya
    alegreya-sans
    ibm-plex
    source-sans
    source-serif
    source-code-pro
    jetbrains-mono
    fira-code
    open-sans
    lato
    liberation_ttf
    dejavu_fonts
  ];

  virtualisation.oci-containers.containers.euro-office = {
    image = "ghcr.io/euro-office/documentserver:latest";
    podman.user = "podman";
    ports = [ "127.0.0.1:7979:80" ];
    capabilities = {
      MKNOD = false;
      NET_RAW = false;
      AUDIT_WRITE = false;
    };
    extraOptions = [
      "--security-opt=no-new-privileges"
    ];
    environmentFiles = [
      config.age.secrets.onlyoffice-docker-jwt.path
    ];
    labels."io.containers.autoupdate" = "registry";
    volumes = fontVolumes;
  };

  # Configure the OCI Containers for Typst Editor (app + isolated compiler)
  virtualisation.oci-containers.containers."typst-compiler" = {
    image = typstEditorImage;
    autoStart = true;
    podman.user = "podman";
    user = "999:999";
    entrypoint = "uvicorn";
    cmd = [
      "backend.compiler:app"
      "--uds"
      "/run/typst/compiler.sock"
      "--no-access-log"
    ];
    capabilities.ALL = false;

    environment = {
      DATA_DIR = "/var/cache/typst";
      FONTS_DIR = "/app/compiler-assets/fonts";
      TYPST_PACKAGE_PATH = "/app/compiler-assets/packages";
    };

    volumes = [
      "/run/typst-compiler-socket:/run/typst:U"
      "/var/lib/typst-editor/compiler-assets:/app/compiler-assets:ro"
      "/var/cache/typst-compiler:/var/cache/typst:U"
    ]
    ++ fontVolumes;

    extraOptions = [
      "--read-only"
      "--tmpfs=/tmp:size=1g,noexec,nosuid,nodev"
      "--security-opt=no-new-privileges"
      "--pids-limit=100"
      "--health-cmd=python -c \"import httpx; httpx.Client(transport=httpx.HTTPTransport(uds='/run/typst/compiler.sock')).get('http://compiler/healthz').raise_for_status()\""
      "--health-start-period=30s"
      "--health-interval=30s"
      "--health-timeout=5s"
      "--log-opt=max-size=10m"
      "--log-opt=max-file=3"
    ];

    labels."io.containers.autoupdate" = "registry";
  };

  virtualisation.oci-containers.containers."typst-editor" = {
    image = typstEditorImage;
    autoStart = true;
    dependsOn = [ "typst-compiler" ];
    podman.user = "podman";
    user = "999:999";
    capabilities.ALL = false;

    ports = [
      "127.0.0.1:8978:8978"
    ];

    environment = {
      DATA_DIR = "/app/data";
      HOST = "0.0.0.0";
      PORT = "8978";
      TYPST_SOCKET = "/run/typst/compiler.sock";
      TRUST_PROXY = "true";
      COOKIE_SECURE = "true";
      OIDC_ISSUER_URL = "https://idm.plamper.org/oauth2/openid/typst";
      OIDC_CLIENT_ID = "typst";
      OIDC_REDIRECT_URI = "https://typst.plamper.org/api/oidc/callback";
      OIDC_PROVIDER_NAME = "Kanidm";
      OIDC_AUTO_REDIRECT = "true";
      DISABLE_PASSWORD_LOGIN = "true";
    };

    environmentFiles = [
      config.age.secrets.typst-editor-invite-token.path
      config.age.secrets.typst-editor-oidc-secret.path
    ];

    volumes = [
      "/mnt/data-pool/typst:/app/data:U"
      "/run/typst-compiler-socket:/run/typst:ro"
      "/var/lib/typst-editor/compiler-assets:/app/compiler-assets:U"
    ]
    ++ fontVolumes;

    extraOptions = [
      "--security-opt=no-new-privileges"
      "--stop-timeout=15"
      "--log-opt=max-size=10m"
      "--log-opt=max-file=3"
    ];

    labels."io.containers.autoupdate" = "registry";
  };

  systemd.services.podman-auto-update =
    let
      updateScript = pkgs.writeShellApplication {
        name = "podman-auto-update";
        runtimeInputs = [
          config.virtualisation.podman.package
          pkgs.coreutils
        ];
        text = ''
          runtime_dir="''${RUNTIME_DIRECTORY:-/run/podman-auto-update}"
          outfile="$runtime_dir/dry-run.out"
          errfile="$runtime_dir/dry-run.err"
          pull_out="$runtime_dir/pull.out"
          pull_err="$runtime_dir/pull.err"
          restart_file="$runtime_dir/restart-units"

          run_logged() {
            local out="$1" err="$2" rc=0
            shift 2
            "$@" </dev/null >"$out" 2>"$err" || rc=$?
            [ ! -s "$err" ] || cat "$err" >&2
            if [ "$rc" -ne 0 ]; then
              [ ! -s "$out" ] || cat "$out" >&2
              exit "$rc"
            fi
            [ ! -s "$out" ] || cat "$out"
          }

          rm -f "$outfile" "$errfile" "$pull_out" "$pull_err" "$restart_file"

          # Check registry digests without invoking rootless RestartUnit:
          # NixOS oci-containers define system units, which do not exist on systemd --user.
          run_logged "$outfile" "$errfile" podman auto-update --dry-run --format '{{.Unit}}|{{.Image}}|{{.Updated}}'

          while IFS='|' read -r unit image updated; do
            [ -n "$image" ] || continue
            if [ "$updated" = "failed" ]; then
              echo "podman auto-update reported failed status for $unit ($image)" >&2
              exit 1
            fi
            [ "$updated" = "pending" ] || continue

            echo "Pulling updated image $image for $unit..."
            run_logged "$pull_out" "$pull_err" podman pull "$image"

            if [[ "$unit" =~ ^podman-[a-zA-Z0-9_.@-]+\.service$ ]]; then
              printf '%s\n' "$unit" >> "$restart_file"
            else
              echo "Refusing unexpected unit name '$unit'" >&2
              exit 1
            fi
          done < "$outfile"
        '';
      };
      restartScript = pkgs.writeShellApplication {
        name = "podman-auto-update-restart";
        runtimeInputs = [ pkgs.systemd ];
        text = ''
          runtime_dir="''${RUNTIME_DIRECTORY:-/run/podman-auto-update}"
          restart_file="$runtime_dir/restart-units"
          [ -s "$restart_file" ] || exit 0
          while IFS= read -r unit; do
            [ -n "$unit" ] || continue
            echo "Restarting updated service $unit..."
            systemctl restart "$unit" </dev/null
          done < "$restart_file"
        '';
      };
    in
    {
      description = "Podman auto-update";
      after = [
        "network-online.target"
        "user@${toString config.users.users.podman.uid}.service"
      ];
      wants = [
        "network-online.target"
        "user@${toString config.users.users.podman.uid}.service"
      ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = [
          ""
          "${updateScript}/bin/podman-auto-update"
        ];
        ExecStartPost = [
          ""
          "+${restartScript}/bin/podman-auto-update-restart"
        ];
        User = "podman";
        Group = "podman";
        RuntimeDirectory = "podman-auto-update";
        # Omit NoNewPrivileges/RestrictNamespaces/RestrictSUIDSGID for rootless newuidmap,
        # omit ProtectHome because systemd's ProtectHome blocks /run/user/<uid>,
        # and omit PrivateDevices so fuse-overlayfs retains /dev/fuse access.
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        LockPersonality = true;
      };
      environment = {
        HOME = config.users.users.podman.home;
        XDG_RUNTIME_DIR = "/run/user/${toString config.users.users.podman.uid}";
      };
    };

  systemd.timers.podman-auto-update = {
    description = "Podman auto-update timer";
    timerConfig = {
      OnCalendar = "Mon 02:00";
      Persistent = true;
    };
    wantedBy = [ "timers.target" ];
  };
}
