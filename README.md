# finals-id-nix

Nix flake for the finals.id desktop companion app. It installs the official Linux build on NixOS.

The Nix files in this repo use the MIT licence. The source code of the app is private, so Nix calls the app an unfree package. Nix installs unfree packages only when you allow them. You do not need to set `allowUnfree` when you install the app with the module or the packages of this flake. If you use the overlay or build the app another way, set `nixpkgs.config.allowUnfree = true`. The flake downloads the app from the finals.id update server.

## Requirements

- NixOS on x86_64 or aarch64.
- Flakes enabled.
- `programs.steam.enable = true`. The app talks to the running Steam client.

## Use

Add the flake as an input and load the module:

```nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.finals-id.url = "github:FinalsTracker/finals-id-nix";
  inputs.finals-id.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { nixpkgs, finals-id, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        finals-id.nixosModules.default
        {
          programs.steam.enable = true;
          programs.finals-id.enable = true;
        }
      ];
    };
  };
}
```

The module fails the build when `programs.steam.enable` is false.

You can also run the package once:

```sh
nix run github:FinalsTracker/finals-id-nix
```

An overlay is available as `overlays.default`. It adds `pkgs.finals-id`. Your own nixpkgs must then allow unfree packages.

## Options

- `programs.finals-id.enable`: install the app.
- `programs.finals-id.package`: the package to install. The default comes from this flake.

## Optional settings

If the window stays blank, turn off the WebKit DMA-BUF renderer:

```nix
environment.sessionVariables.WEBKIT_DISABLE_DMABUF_RENDERER = "1";
```

Make sure OpenGL drivers are on:

```nix
hardware.graphics.enable = true;
```

## How updates work

The app does not update itself when you install it with Nix.

The desktop release workflow starts the update after it uploads the app files. The job waits until every file of the new release is online and every signature checks out. It waits up to 10 minutes. It then builds the packages, runs `nix flake check` and commits the new `sources.json`.

The flake follows each app release within minutes. Run `nix flake update finals-id` to get it.

If the flake lags, a maintainer runs the update workflow by hand in the Actions tab.

## Report problems

Open an issue in this repo for Nix packaging problems. Include your NixOS version and the output of:

```sh
finals-id --ticket > /dev/null; echo "exit=$?"
```

Exit code 2 means the app could not reach Steam. For problems inside the app, use the support channels on https://finals.id.

## Status

The first app release with a `.deb` on the update server is 2.7.0. Until the update job finds it, `sources.json` holds placeholder hashes and the packages do not build.

## Packages

- `default`: the `.deb` from the finals.id update server, unpacked and patched. It uses WebKitGTK, GTK, libsoup and GStreamer from nixpkgs. It carries no bundled libraries.
- `appimage`: the AppImage in an FHS wrapper. It keeps its bundled libraries. Use it if `default` fails on your system:

```nix
programs.finals-id.package = finals-id.packages.x86_64-linux.appimage;
```
