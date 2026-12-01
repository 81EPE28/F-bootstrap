{
  pkgs ? null,
  system ? "x86_64-linux",
}:
let
  nixPkgs =
    if pkgs != null then
      pkgs
    else
      import (builtins.fetchGit {
        url = "https://github.com/NixOS/nixpkgs.git";
        ref = "master";
      }) { inherit system; };
  boot = nixPkgs.minimal-bootstrap;
in
{
  bootstrapSrc = ./src;
  minimalBootstrap = boot;
  tccCompiler = boot.tinycc-musl.compiler;
  tccLibs = boot.tinycc-musl.libs;
  bootMusl = boot.musl;
}
