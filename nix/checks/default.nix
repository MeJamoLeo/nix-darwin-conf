{
  self,
  pkgs,
}: let
  inherit (pkgs) lib;

  lock = lib.importJSON (self + "/flake.lock");
  rootInputs = lock.nodes.${lock.root}.inputs;
  # In flake.lock a `follows` is a list (an input path); an independent pin is a node name.
  isIndependent = node: input: builtins.isString node.inputs.${input};

  independentPins =
    isIndependent lock.nodes.${lock.root} "nixpkgs-stable"
    && isIndependent lock.nodes.${lock.root} "nixpkgs-claude"
    && isIndependent lock.nodes.${rootInputs.hermes-agent} "nixpkgs";

  publicOutputs =
    self.homeModules ? tmux
    && self.homeModules ? forge
    && self.nixosModules ? claude-managed-settings
    && self ? sshKeys;

  passIf = name: condition: message:
    pkgs.runCommandLocal name {} (
      assert lib.assertMsg condition message; "touch $out"
    );
in {
  comment-rule = pkgs.runCommandLocal "comment-rule" {} ''
    bash ${./comment-rule.sh} ${self} ${./comment-baseline.txt}
    touch $out
  '';

  independent-pins =
    passIf "independent-pins" independentPins
    "nixpkgs-stable, nixpkgs-claude and hermes-agent's nixpkgs must not follow another input: each is updated or built on its own nixpkgs.";

  public-outputs =
    passIf "public-outputs" publicOutputs
    "homeModules.{tmux,forge}, nixosModules.claude-managed-settings and sshKeys are consumed by other repositories: keep the output names.";
}
