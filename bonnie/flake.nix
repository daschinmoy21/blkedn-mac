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
      $CC -fobjc-arc -O2 -Wall -Werror -framework Carbon -framework Cocoa -framework CoreAudio -framework IOKit -framework QuartzCore -framework ServiceManagement \
        ${./src}/main.m -o $app/MacOS/Bonnie
      cp ${./Info.plist} $app/Info.plist
      cp ${./Bonnie.icns} $app/Resources/Bonnie.icns
      cp ${./.claude/skills/add-a-pet/SKILL.md} $app/Resources/SKILL.md
      cp -r ${./pets} $app/Resources/Pets
      # Not a link, or he wouldn't find what's in his app.
      printf '#!/bin/sh\nexec "%s" "$@"\n' $app/MacOS/Bonnie > $out/bin/bonnie
      chmod +x $out/bin/bonnie
    '';
  };
}
