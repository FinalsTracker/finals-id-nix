{
  lib,
  stdenv,
  appimageTools,
  fetchurl,
  sources,
}:

let
  pname = "finals-id";
  inherit (sources) version;
  system = stdenv.hostPlatform.system;
  source =
    sources.${system}.appimage or (throw "finals-id: no AppImage for ${system}. Supported: x86_64-linux, aarch64-linux");

  src = fetchurl {
    # The CDN file name has spaces. Use a plain store name.
    name = "finals-id-${version}.AppImage";
    inherit (source) url hash;
  };

  extracted = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraPkgs = pkgs: [ pkgs.libgpg-error ];

  extraInstallCommands = ''
    # Desktop entry and icons from the AppImage, so the app shows in menus.
    for f in ${extracted}/*.desktop; do
      install -Dm444 "$f" "$out/share/applications/finals-id.desktop"
      sed -i 's|^Exec=.*|Exec=finals-id %U|' "$out/share/applications/finals-id.desktop"
    done
    if [ -d ${extracted}/usr/share/icons ]; then
      mkdir -p $out/share
      cp -r ${extracted}/usr/share/icons $out/share/icons
    fi
  '';

  meta = {
    description = "finals.id desktop companion app";
    homepage = "https://finals.id";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "finals-id";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
