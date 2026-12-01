{
  description = "F-bootstrap: standalone minimal bootstrap seed repository for Finix";

  outputs =
    { self }:
    let
      forAllSystems = f: builtins.listToAttrs (map (system: {
        name = system;
        value = f system;
      }) [ "x86_64-linux" "aarch64-linux" ]);
    in
    {
      packages = forAllSystems (system:
        let
          b = import ./default.nix { inherit system; };
        in
        {
          default = b.tccCompiler;
          inherit (b) tccCompiler tccLibs bootMusl;
        }
      );
      lib = forAllSystems (system: import ./default.nix { inherit system; });
    };
}
