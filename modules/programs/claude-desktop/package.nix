# Claude Desktop, repackaged from Anthropic's official Debian build
# (https://code.claude.com/docs/en/desktop-linux). There's no nixpkgs package.
#
# To update: take Version/SHA256 for the newest claude-desktop from
# https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages
# (convert the hash with: nix hash convert --hash-algo sha256 <hex>)
{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  wrapGAppsHook3,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libGL,
  libnotify,
  libsecret,
  libseccomp,
  libcap_ng,
  libxkbcommon,
  nspr,
  nss,
  pango,
  pipewire,
  systemd,
  util-linux,
  vulkan-loader,
  xdg-utils,
  libx11,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxrandr,
  libxtst,
  libxcb,
  libxshmfence,
}: let
  # Libraries Electron dlopen()s at runtime (not visible to autoPatchelf).
  runtimeLibs = [libGL libnotify libsecret pipewire systemd vulkan-loader];
in
  stdenv.mkDerivation rec {
    pname = "claude-desktop";
    version = "6.28899.6";

    src = fetchurl {
      url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
      sha256 = "7e381601d86570149643d52e9b89c26575ab12fa788aa41ffdd4cca5b0638cf8";
    };

    nativeBuildInputs = [dpkg autoPatchelfHook makeWrapper wrapGAppsHook3];

    buildInputs =
      [
        alsa-lib
        at-spi2-atk
        at-spi2-core
        cairo
        cups
        dbus
        expat
        glib
        gtk3
        libdrm
        libgbm
        libxkbcommon
        libseccomp # bundled virtiofsd (Cowork)
        libcap_ng
        nspr
        nss
        pango
        stdenv.cc.cc.lib
        util-linux # libuuid
        libx11
        libxcomposite
        libxdamage
        libxext
        libxfixes
        libxrandr
        libxtst
        libxcb
        libxshmfence
      ]
      ++ runtimeLibs;

    dontWrapGApps = true; # folded into the makeWrapper call below

    # Plain `dpkg-deb -x` fails trying to set chrome-sandbox setuid.
    unpackPhase = "dpkg-deb --fsys-tarfile $src | tar -x --no-same-owner --no-same-permissions";

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin $out/lib
      cp -r usr/lib/claude-desktop $out/lib/
      cp -r usr/share $out/
      # Setuid sandbox helper can't be setuid in the store; Chromium falls
      # back to user-namespace sandboxing, which NixOS allows.
      rm -f $out/lib/claude-desktop/chrome-sandbox
      runHook postInstall
    '';

    postFixup = ''
      makeWrapper $out/lib/claude-desktop/claude-desktop $out/bin/claude-desktop \
        "''${gappsWrapperArgs[@]}" \
        --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs} \
        --prefix PATH : ${lib.makeBinPath [xdg-utils]} \
        --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"
    '';

    meta = {
      description = "Claude desktop app (official Linux beta build)";
      homepage = "https://claude.ai/download";
      license = lib.licenses.unfree;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      platforms = ["x86_64-linux"];
      mainProgram = "claude-desktop";
    };
  }
