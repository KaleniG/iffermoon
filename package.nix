{ lib
, stdenv
, makeWrapper
, makeDesktopItem
, copyDesktopItems
, winePackages
  # Not called "wine", or callPackage would fill in the stable 11.0.
, winePackage ? (if lib.versionAtLeast winePackages.stable.version "11.21" then winePackages.stable else winePackages.unstable)
, coreutils
, findutils
, gnugrep
, gnused
, libx11
, libxrandr
, libnotify
, p7zip
, util-linux
, xdotool
, pkgsCross
  # Where the game is kept, e.g. "$HOME/Games/Iffermoon".
  # null: ~/.local/share/iffermoon
, gameFolder ? null
}:

let
  # Two small Windows programs that are loaded with the game, see the folder mouse
  helper = (pkgsCross.mingw-msvcrt-i686 or pkgsCross.mingw32).stdenv.mkDerivation {
    name = "iffermoon-helper";
    src = ./mouse;
    buildPhase = ''
      $CC -O2 -Wall -Wextra -static -o start.exe start.c
      $CC -O2 -Wall -Wextra -static -shared -o mouse.dll mouse.c
    '';
    installPhase = "install -Dm644 -t $out start.exe mouse.dll";
  };

  wrapperArgs = [
    "--set" "IFFERMOON_PACKAGED" "1"
    "--prefix" "PATH" ":" (lib.makeBinPath [
      winePackage coreutils findutils gnugrep gnused libnotify p7zip util-linux xdotool
    ])
  ] ++ lib.optionals (gameFolder != null) [
    # Double quotes, so that $HOME in it works.
    "--run" ''export IFFERMOON_DIR="''${IFFERMOON_DIR:-${gameFolder}}"''
  ];
in
stdenv.mkDerivation {
  pname = "iffermoon";
  version = "1.0.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./iffermoon ./icon.png ./bars.c ./cover.c ./mouse ];
  };

  nativeBuildInputs = [ makeWrapper copyDesktopItems ];
  buildInputs = [ libx11 libxrandr ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    $CC -O2 -Wall -Wextra -o bars bars.c -lX11
    $CC -O2 -Wall -Wextra -o cover cover.c -lX11 -lXrandr
    runHook postBuild
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "iffermoon";
      desktopName = "Iffermoon";
      comment = "An action role-playing game on another world";
      exec = "iffermoon";
      icon = "iffermoon";
      categories = [ "Game" ];
      startupWMClass = "iffermoon.exe";
    })
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 iffermoon $out/bin/iffermoon
    install -Dm644 icon.png $out/share/icons/hicolor/256x256/apps/iffermoon.png
    install -Dm755 bars $out/libexec/iffermoon/bars
    install -Dm755 cover $out/libexec/iffermoon/cover
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/iffermoon ${lib.escapeShellArgs wrapperArgs} --set IFFERMOON_BARS $out/libexec/iffermoon/bars --set IFFERMOON_COVER $out/libexec/iffermoon/cover --set IFFERMOON_HELPER ${helper}
  '';

  meta = {
    description = "Setup and launcher for Iffermoon (2008) with Wine; the game itself is not included";
    homepage = "https://github.com/KaleniG/iffermoon";
    license = lib.licenses.mit;
    mainProgram = "iffermoon";
    platforms = [ "x86_64-linux" ];
  };
}
