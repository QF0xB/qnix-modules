# CodeGraph refuses to start on Node.js 25 and later because of a V8 WASM
# allocator crash (colbymchenry/codegraph#81), and nixpkgs defaults to Node.js 26.
{
  buildNpmPackage,
  llm-agents,
  nodejs_22,
}:

llm-agents.codegraph.override {
  buildNpmPackage = buildNpmPackage.override { nodejs = nodejs_22; };
}
