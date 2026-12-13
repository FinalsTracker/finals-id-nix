# The finals.id .deb, unpacked and patched against nixpkgs libraries.
# No bundled libraries: WebKitGTK, GTK, libsoup and GStreamer come from nixpkgs.
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  glib,
  glib-networking,
  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  openssl,
  cairo,
  pango,
  gdk-pixbuf,
  atk,
  librsvg,
  xdotool,
  libayatana-appindicator,
  gst_all_1,
  sources,
}:

let
  system = stdenv.hostPlatform.system;
  source =
    sources.${system}.deb
      or (throw "finals-id: no .deb for ${system}. Supported: x86_64-linux, aarch64-linux");
in
stdenv.mkDerivation {
  pname = "finals-id";
  inherit (sources) version;

  src = fetchurl {
    # The CDN file name has spaces. Use a plain store name.
    name = "finals-id-${sources.version}.deb";
    inherit (source) url hash;
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    glib
    glib-networking
    gtk3
    webkitgtk_4_1
    libsoup_3
    openssl
    cairo
    pango
    gdk-pixbuf
    atk
    librsvg
    xdotool
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
  ];

  # The tray icon library loads this one with dlopen at run time.
  runtimeDependencies = [ libayatana-appindicator ];

  unpackCmd = "dpkg-deb -x $curSrc .";
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 usr/bin/finals-companion $out/bin/finals-id

    # Tauri puts resources in usr/lib/<product name>/. The name has spaces.
    install -Dm444 usr/lib/*/libsteam_api.so $out/lib/libsteam_api.so

    for f in usr/share/applications/*.desktop; do
      install -Dm444 "$f" $out/share/applications/finals-id.desktop
      sed -i 's|^Exec=.*|Exec=finals-id|' $out/share/applications/finals-id.desktop
    done
    if [ -d usr/share/icons ]; then
      mkdir -p $out/share
      cp -r usr/share/icons $out/share/icons
    fi

    runHook postInstall
  '';

  # The binary has RUNPATH $ORIGIN and expects libsteam_api.so beside it.
  # In the .deb the library sits elsewhere, so point the patcher at $out/lib.
  preFixup = ''
    addAutoPatchelfSearchPath $out/lib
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
