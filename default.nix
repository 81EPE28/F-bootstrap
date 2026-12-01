{
  pkgs ? null,
  system ? "x86_64-linux",
}:
let
  isLinux = builtins.match ".*-linux" system != null;
  arch = builtins.head (builtins.split "-" system);
  is64bit = arch == "x86_64" || arch == "aarch64";

  buildPlatform = {
    config = system;
    system = system;
    parsed = {
      cpu = { name = arch; };
      kernel = { name = if isLinux then "linux" else "none"; };
      abi = { name = if isLinux then "musl" else "unknown"; };
    };
    libc = if isLinux then "musl" else "none";
    isUnix = true;
    isLinux = isLinux;
    isLittleEndian = arch != "powerpc64";
    isBigEndian = arch == "powerpc64";
    isAarch64 = arch == "aarch64";
    isx86_64 = arch == "x86_64";
    isX86_64 = arch == "x86_64";
    isPowerpc64 = arch == "powerpc64";
    isRiscV = arch == "riscv64" || arch == "riscv32";
    inherit is64bit;
    canExecute = _: system == builtins.currentSystem;
  };
  hostPlatform = buildPlatform;

  lib = rec {
    id = x: x;
    const = x: _: x;
    flip = f: a: b: f b a;

    systems = {
      elaborate = sys:
        if builtins.isAttrs sys then sys
        else
          let
            parts = builtins.split "-" sys;
            c = builtins.elemAt parts 0;
            k = if builtins.length parts > 2 then builtins.elemAt parts 2 else "linux";
            bits64 = c == "x86_64" || c == "aarch64";
          in {
            config = sys;
            system = sys;
            parsed = {
              cpu = { name = c; };
              kernel = { name = k; };
              abi = { name = "musl"; };
            };
            libc = "musl";
            isUnix = true;
            isLinux = k == "linux";
            isLittleEndian = c != "powerpc64";
            isBigEndian = c == "powerpc64";
            isAarch64 = c == "aarch64";
            isx86_64 = c == "x86_64";
            isX86_64 = c == "x86_64";
            isPowerpc64 = c == "powerpc64";
            isRiscV = c == "riscv64" || c == "riscv32";
            is64bit = bits64;
            canExecute = _: sys == builtins.currentSystem;
          };
    };

    lists = {
      optional = cond: elem: if cond then [ elem ] else [ ];
      concatLists = builtins.concatLists;
      flatten = x:
        if builtins.isList x then
          builtins.concatMap lib.lists.flatten x
        else [ x ];
    };
    inherit (lists) optional concatLists flatten;

    attrs = {
      optionalAttrs = cond: as: if cond then as else { };
      mapAttrs = builtins.mapAttrs;
      filterAttrs = pred: as:
        builtins.listToAttrs (
          map (name: { inherit name; value = as.${name}; })
            (builtins.filter (name: pred name as.${name}) (builtins.attrNames as))
        );
      recurseIntoAttrs = as: as // { recurseForDerivation = true; };
    };
    inherit (attrs) optionalAttrs mapAttrs filterAttrs recurseIntoAttrs;

    strings = {
      optionalString = cond: str: if cond then str else "";
      concatStringsSep = builtins.concatStringsSep;
      concatMapStringsSep = sep: f: list:
        builtins.concatStringsSep sep (map f list);
      concatLines = list: builtins.concatStringsSep "\n" list + (if list == [ ] then "" else "\n");
      toLower = str:
        let
          upper = [
            "A" "B" "C" "D" "E" "F" "G" "H" "I" "J" "K" "L" "M"
            "N" "O" "P" "Q" "R" "S" "T" "U" "V" "W" "X" "Y" "Z"
          ];
          lower = [
            "a" "b" "c" "d" "e" "f" "g" "h" "i" "j" "k" "l" "m"
            "n" "o" "p" "q" "r" "s" "t" "u" "v" "w" "x" "y" "z"
          ];
        in
        builtins.replaceStrings upper lower str;
      replaceString = from: to: str:
        builtins.replaceStrings [ from ] [ to ] str;
      replaceStrings = builtins.replaceStrings;
      removePrefix = prefix: str:
        let
          len = builtins.stringLength prefix;
        in
        if len <= builtins.stringLength str && builtins.substring 0 len str == prefix then
          builtins.substring len (builtins.stringLength str - len) str
        else str;
      removeSuffix = suffix: str:
        let
          sLen = builtins.stringLength str;
          xLen = builtins.stringLength suffix;
        in
        if xLen <= sLen && builtins.substring (sLen - xLen) xLen str == suffix then
          builtins.substring 0 (sLen - xLen) str
        else str;
    };
    inherit (strings)
      optionalString
      concatStringsSep
      concatMapStringsSep
      concatLines
      toLower
      replaceString
      replaceStrings
      removePrefix
      removeSuffix
      ;

    versions = {
      major = v: builtins.head (builtins.split "\\." v);
      majorMinor = v:
        let parts = builtins.filter builtins.isString (builtins.split "\\." v);
        in "${builtins.elemAt parts 0}.${if builtins.length parts > 1 then builtins.elemAt parts 1 else "0"}";
    };

    makeBinPath = pkgsList:
      builtins.concatStringsSep ":" (map (p: "${p}/bin") pkgsList);

    getExe = pkg: pkg.meta.mainProgram or "${pkg}/bin/${pkg.pname or (builtins.parseDrvName pkg.name).name}";
    getExe' = pkg: exe: "${pkg}/bin/${exe}";

    extendDerivation = _condition: extraAttrs: drv:
      drv // extraAttrs // {
        overrideAttrs = f:
          let
            updated = f drv;
          in
          extendDerivation _condition extraAttrs (drv // updated);
      };

    callPackageWith = autoArgs: fn: args:
      let
        f = if builtins.isFunction fn then fn else import fn;
        fargs = builtins.functionArgs f;
        baseAuto = {
          inherit lib;
          newScope = extra: lib.callPackageWith (autoArgs // extra);
        } // autoArgs;
        merged = baseAuto // args;
        presentNames = builtins.filter (name: merged ? ${name}) (builtins.attrNames fargs);
        resolved = builtins.listToAttrs (
          map (name: {
            inherit name;
            value = merged.${name};
          }) presentNames
        );
      in
      f resolved;

    newScope = extra: lib.callPackageWith ({ inherit lib; } // extra);

    makeScope = newScopeFn: definition:
      let
        self = definition ({ callPackage = self.newScope { }; } // self) // {
          newScope = scope: newScopeFn (self // scope);
          callPackage = self.newScope { };
        };
      in
      self;

    licenses = {
      bsdOriginal = "BSD-original";
      gpl2Only = "GPL-2.0-only";
      gpl3Only = "GPL-3.0-only";
      gpl3Plus = "GPL-3.0-or-later";
      lgpl21Only = "LGPL-2.1-only";
      lgpl2Plus = "LGPL-2.1-or-later";
      lgpl3Plus = "LGPL-3.0-or-later";
      mit = "MIT";
      psfl = "PSF";
      zlib = "Zlib";
    };

    platforms = {
      all = [ "x86_64-linux" "i686-linux" "aarch64-linux" ];
      linux = [ "x86_64-linux" "i686-linux" "aarch64-linux" ];
      unix = [ "x86_64-linux" "i686-linux" "aarch64-linux" ];
    };

    teams = {
      minimal-bootstrap = { name = "minimal-bootstrap"; };
    };
  };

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
      hashVal =
        if args ? sha256 then args.sha256
        else if args ? hash then args.hash
        else throw "mkFetchurl requires sha256 or hash for ${url}";
    in
    builtins.fetchurl {
      inherit url;
      sha256 = hashVal;
    };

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
  inherit scope bootSrc lib;
  minimalBootstrap = bootSrc;
  bootMusl = bootSrc.musl;
  tccCompiler = tccPkg.compiler or tccPkg;
  tccLibs = tccPkg.libs or tccPkg;
}
