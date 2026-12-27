# fastmcp 3.4.7 fails test_storage_data_structure: the stored OAuth client
# data now carries an allowed_redirect_uri_patterns key the test does not expect.
{ mcp-nixos, python3Packages }:

mcp-nixos.override {
  python3Packages = python3Packages.overrideScope (
    final: prev: {
      fastmcp = prev.fastmcp.overridePythonAttrs (old: {
        disabledTests = (old.disabledTests or [ ]) ++ [ "test_storage_data_structure" ];
      });
    }
  );
}
