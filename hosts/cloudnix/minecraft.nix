{
  lib,
  pkgs,
  ...
}:
let
  distantHorizonsConfig = pkgs.writeTextDir "DistantHorizons.toml" ''
    [common.worldGenerator]
    enableDistantGeneration = true
    distantGeneratorMode = "INTERNAL_SERVER"

    [server]
    enableServerGeneration = true
    maxGenerationRequestDistance = 256
    maxSyncOnLoadRequestDistance = 256
    synchronizeOnLoad = true
  '';

  modrinthProjects = [
    # Core API
    "fabric-api"

    # Distant Horizons (server-side LOD generation & sync)
    "distanthorizons"

    # World generation (terrain & vanilla-friendly biome overhaul)
    "lithostitched"
    "lithosphere"
    "wwoo:beta"
    "betternether"
    "betterend"

    # Structures: Dungeons and Taverns + vanilla-friendly overhauls, Towns and Towers, spacing
    "dungeons-and-taverns"
    "dungeons-and-taverns-stronghold-overhaul"
    "dungeons-and-taverns-mineshaft-overhaul"
    "dungeons-and-taverns-ocean-monument-overhaul"
    "dungeons-and-taverns-ancient-city-overhaul"
    "dungeons-and-taverns-woodland-mansion-overhaul"
    "dungeons-and-taverns-nether-fortress-overhaul"
    "dungeons-and-taverns-desert-temple-overhaul"
    "dungeons-and-taverns-jungle-temple-overhaul"
    "dungeons-and-taverns-pillager-outpost-overhaul"
    "dungeons-and-taverns-swamp-hut-overhaul"
    "towns-and-towers"
    "sparsestructures"

    # Performance tweaks & chunk pre-generation
    "lithium"
    "ferrite-core"
    "krypton"
    "scalablelux:alpha"
    "c2me-fabric:alpha"
    "chunky"
    "servercore"
    "structure-layout-optimizer"

    # SMP utilities
    "spark"
    "ledger"
    "tabtps"
    "styled-chat"
    "styledplayerlist"
    "universal-graves"
    "lootr"
    "hts-treechop-recontinued"
    "inventory-sorting"
    "sdlink"
    "lock-end"
    "set-world-spawn-point"
    "travelersbackpack"
    "rei"
  ];
in
{
  virtualisation.podman.enable = true;
  virtualisation.oci-containers.backend = "podman";

  users.users.minecraft = {
    isSystemUser = true;
    group = "minecraft";
    home = "/var/lib/minecraft";
    createHome = true;
    uid = 961;
    autoSubUidGidRange = true;
    linger = true;
  };

  users.groups.minecraft = {
    gid = 961;
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/minecraft/data 0750 minecraft minecraft -"
  ];

  networking.firewall.allowedTCPPorts = [ 25565 ];

  virtualisation.oci-containers.containers.minecraft = {
    image = "docker.io/itzg/minecraft-server:java25";
    autoStart = true;
    podman.user = "minecraft";
    user = "1000:1000";
    capabilities.ALL = false;

    ports = [
      "25565:25565"
    ];

    volumes = [
      "/var/lib/minecraft/data:/data"
      "${distantHorizonsConfig}:/config:ro"
    ];

    environment = {
      EULA = "TRUE";
      TYPE = "FABRIC";
      VERSION = "26.3";
      TZ = "Europe/Berlin";

      # 8G heap for 12GB ARM64 host with Generational ZGC (recommended by Distant Horizons on Java 25)
      MEMORY = "8G";
      JVM_XX_OPTS = "-XX:+UseZGC";

      # Server settings
      MOTD = "Version 26.3";
      SEED = "0";
      DIFFICULTY = "hard";
      MODE = "survival";
      MAX_PLAYERS = "20";
      ONLINE_MODE = "TRUE";
      # Whitelisting is handled by Simple Discord Link (sdlink) Access Control
      ENABLE_WHITELIST = "FALSE";
      ENFORCE_WHITELIST = "FALSE";
      VIEW_DISTANCE = "6";
      SIMULATION_DISTANCE = "6";
      SPAWN_PROTECTION = "30";
      ALLOW_FLIGHT = "TRUE";

      # Modrinth mod management
      MODRINTH_DOWNLOAD_DEPENDENCIES = "required";
      MODRINTH_ALLOWED_VERSION_TYPE = "release";
      MODRINTH_PROJECTS = lib.concatStringsSep "\n" modrinthProjects;
    };

    extraOptions = [
      "--userns=keep-id:uid=1000,gid=1000"
      "--security-opt=no-new-privileges"
      "--stop-timeout=60"
      "--log-opt=max-size=20m"
    ];
  };
}
