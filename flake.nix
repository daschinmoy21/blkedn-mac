{
  description = "blkedn-mac: macOS home-manager mirror of the blkedn NixOS config (nvim only, for now)";

  inputs = {
    # The main config. Source of truth: its modules are imported from here, never copied.
    blkedn.url = "github:daschinmoy21/blkedn";

    # Reuse blkedn's pins so the Mac gets exactly the same nvim and plugin versions.
    nixpkgs.follows = "blkedn/nixpkgs";
    home-manager.follows = "blkedn/home-manager";
    nvf.follows = "blkedn/nvf";

    # claude-code and friends. Own pin (not blkedn's) so `update` gets the latest claude-code.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # Bonnie the dog (./pets), his own app. Still only on this Mac.
    bonnie = {
      url = "git+file:///Users/daschinmoy/bonnie";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Differ: git review view for Neovim (own plugin, no flake).
    differ = {
      url = "github:daschinmoy21/differ";
      flake = false;
    };
  };

  outputs = {
    nixpkgs,
    home-manager,
    ...
  } @ inputs: let
    mkHome = system: let
      pkgs = nixpkgs.legacyPackages.${system};
      # No codex on the Mac: blkedn's rice/nvf.nix installs codex-acp (a slow Rust build
      # whenever llm-agents updates). Swap it for an empty package; home.nix points avante at claude.
      agents = inputs.llm-agents.packages.${system};
      inputs' =
        inputs
        // {
          llm-agents =
            inputs.llm-agents
            // {
              packages = inputs.llm-agents.packages // {${system} = agents // {codex-acp = pkgs.emptyDirectory;};};
            };
        };
    in
      home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        # blkedn's modules expect `inputs` (they use inputs.nvf).
        extraSpecialArgs = {inputs = inputs';};
        modules = [./home.nix];
      };
  in {
    formatter.aarch64-darwin = nixpkgs.legacyPackages.aarch64-darwin.alejandra;

    # Apple Silicon only: nixpkgs 26.11 dropped x86_64-darwin (Intel Macs).
    homeConfigurations.mac = mkHome "aarch64-darwin";
  };
}
