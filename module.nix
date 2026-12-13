# NixOS module for the finals.id companion app.
# Called with the flake as first argument: nixosModules.default = import ./module.nix self;
self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.finals-id;
in
{
  options.programs.finals-id = {
    enable = lib.mkEnableOption "the finals.id desktop companion app";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "finals-id.packages.\${system}.default";
      description = "The finals.id package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.programs.steam.enable;
        message = ''
          programs.finals-id needs Steam. The app talks to the running Steam client.
          Set programs.steam.enable = true.
        '';
      }
    ];

    environment.systemPackages = [ cfg.package ];

    # Optional settings. Nothing below is on by default.
    #
    # If the app window paints blank (common on some NVIDIA setups), start the app
    # with the WebKit DMA-BUF renderer off:
    #   environment.sessionVariables.WEBKIT_DISABLE_DMABUF_RENDERER = "1";
    #
    # The app needs OpenGL drivers for its web view:
    #   hardware.graphics.enable = true;
  };
}
