{
  pkgs ? null,
  system ? "x86_64-linux",
}:
let
  sources = import ./lon.nix;
  nixPkgs =
    if pkgs != null then
      pkgs
    else
      import sources.nixpkgs { inherit system; };
  boot = nixPkgs.minimal-bootstrap;
in
{
  bootstrapSrc = ./src;
  minimalBootstrap = boot;
  tccCompiler = boot.tinycc-musl.compiler;
  tccLibs = boot.tinycc-musl.libs;
  bootMusl = boot.musl;
}
