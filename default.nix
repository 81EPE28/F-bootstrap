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

  inherit (nixPkgs) lib;

  buildPlatform = lib.systems.elaborate system;
  hostPlatform = buildPlatform;
  config = { contentAddressedByDefault = false; };
  checkMeta = {
    assertValidity = _: _: { handled = true; valid = true; };
    commonMeta = _: { validity, attrs }: (attrs.meta or { }) // {
      name = attrs.name or "${attrs.pname}-${attrs.version}";
      outputsToInstall = (attrs.meta.outputsToInstall or [ "out" ]);
    };
  };

  resolveMirror =
    url:
    if builtins.match "mirror://gnu/.*" url != null then
      builtins.replaceStrings [ "mirror://gnu/" ] [ "https://ftpmirror.gnu.org/" ] url
    else if builtins.match "mirror://sourceforge/.*" url != null then
      builtins.replaceStrings [ "mirror://sourceforge/" ] [ "https://downloads.sourceforge.net/" ] url
    else
      url;

  mkFetchurl =
    args:
    let
      url = resolveMirror args.url;
      cleaned = builtins.removeAttrs args [ "url" ] // { inherit url; };
    in
    nixPkgs.fetchurl cleaned;

  scope = {
    inherit
      lib
      config
      buildPlatform
      hostPlatform
      checkMeta
      ;
    fetchurl = mkFetchurl;
  };

  bootSrc = import ./src scope;
  tccPkg = bootSrc.tinycc-musl or bootSrc.tinycc;
in
{
  inherit scope bootSrc;
  minimalBootstrap = bootSrc;
  bootMusl = bootSrc.musl;
  tccCompiler = tccPkg.compiler or tccPkg;
  tccLibs = tccPkg.libs or tccPkg;
}
