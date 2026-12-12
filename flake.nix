{
  description = "QNix reusable feature modules";

  inputs = {
    qnix-sdk.url = "github:QF0xB/qnix-sdk";
    nix-index-database.url = "github:nix-community/nix-index-database";
  };

  outputs =
    {
      qnix-sdk,
      nix-index-database,
      ...
    }:
    {
      lib.mkQNix =
        {
          namespace ? "qnix",
          context ? { },
        }:
        let
          sdk = qnix-sdk.lib.mkSdk {
            inherit namespace;
            context = context // {
              inherit nix-index-database;
            };
          };
        in
        sdk.mkRepository {
          features = ./features;
          profiles = ./profiles;
        };
    };
}
