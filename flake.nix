{
  description = "Bonnie, a very fun dog who drops by at the bottom of your Mac's screen";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = {nixpkgs, ...}: let
    pkgs = nixpkgs.legacyPackages.aarch64-darwin;
  in {
    formatter.aarch64-darwin = pkgs.alejandra;
    # The app, and `bonnie` to send him commands.
    packages.aarch64-darwin.default = pkgs.runCommandCC "bonnie" {meta.mainProgram = "bonnie";} ''
      app=$out/Applications/Bonnie.app/Contents
      mkdir -p $app/MacOS $app/Resources $out/bin
      $CC -fobjc-arc -O2 -Wall -Werror -framework Cocoa -framework QuartzCore -framework ServiceManagement \
        ${./src}/main.m -o $app/MacOS/Bonnie
      cp ${./Info.plist} $app/Info.plist
      cp ${./Bonnie.icns} $app/Resources/Bonnie.icns
      ln -s $app/MacOS/Bonnie $out/bin/bonnie
    '';
  };
}
