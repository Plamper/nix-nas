{
  description = "Nix-Powered NAS";

  inputs = {
    # Nixpkgs
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko/latest";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    dyn-channels = {
      url = "github:Plamper/Dynamic-Voice-Channels";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    snm = {
      url = "gitlab:simple-nixos-mailserver/nixos-mailserver/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    email-autoconfig = {
      url = "github:plamper/nixos-email-autoconfig";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      agenix,
      deploy-rs,
      disko,
      ...
    }@inputs:
    let
      inherit (self) outputs;
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-linux"
        "i686-linux"
        "x86_64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ];
    in
    {

      devShells = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
          };
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              nix
              agenix.packages.${system}.default
              nixd
              nixfmt
              git
              wireguard-tools
              deploy-rs.packages.${system}.default
              qrencode
              rclone
              restic
            ];
          };
        }
      );

      # NixOS configuration entrypoint
      # Available through 'nixos-rebuild --flake .#your-hostname'
      nixosConfigurations = {
        nix-nas = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit
              inputs
              outputs
              agenix
              ;
          };
          system = "x86_64-linux";
          modules = [
            ./hosts/nix-nas
            agenix.nixosModules.default
          ];
        };

        cloudnix = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit
              inputs
              outputs
              agenix
              ;
          };
          system = "aarch64-linux";
          modules = [
            ./hosts/cloudnix
            agenix.nixosModules.default
            disko.nixosModules.disko
          ];
        };

        vpnnix = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit
              inputs
              outputs
              agenix
              ;
          };
          system = "x86_64-linux";
          modules = [
            "${nixpkgs}/nixos/modules/virtualisation/oci-image.nix"
            ./hosts/vpnnix
            agenix.nixosModules.default
          ];
        };

        mailnix = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit
              inputs
              outputs
              agenix
              ;
          };
          system = "x86_64-linux";
          modules = [
            ./hosts/mailnix
            agenix.nixosModules.default
          ];
        };
      };

      packages.x86_64-linux.vpnnix-oci-image =
        self.nixosConfigurations.vpnnix.config.system.build.OCIImage;

      deploy.nodes = {
        nix-nas = {
          hostname = "nix-nas";
          sshUser = "admin";
          remoteBuild = true;
          profiles.system = {
            user = "root";
            path = deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.nix-nas;
          };
        };

        cloudnix = {
          hostname = "150.230.147.99";
          sshUser = "admin";
          remoteBuild = true;
          profiles.system = {
            user = "root";
            path = deploy-rs.lib.aarch64-linux.activate.nixos self.nixosConfigurations.cloudnix;
          };
        };

        vpnnix = {
          hostname = "129.159.12.97";
          sshUser = "admin";
          remoteBuild = false;
          profiles.system = {
            user = "root";
            path = deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.vpnnix;
          };
        };

        mailnix = {
          hostname = "138.2.190.8";
          sshUser = "admin";
          remoteBuild = false;
          profiles.system = {
            user = "root";
            path = deploy-rs.lib.x86_64-linux.activate.nixos self.nixosConfigurations.mailnix;
          };
        };
      };
    };
}
