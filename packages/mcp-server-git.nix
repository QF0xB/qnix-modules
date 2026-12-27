# mcp-servers-nix gives every reference server the repository's 2.9.0 version,
# while upstream mcp-server-git now publishes calendar versions (2026.12.18),
# so pythonMetadataCheckPhase rejects the build.
{ mcp-server-git }:

mcp-server-git.overrideAttrs { dontCheckPythonMetadata = true; }
