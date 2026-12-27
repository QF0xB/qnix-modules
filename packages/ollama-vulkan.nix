# llama.cpp's Vulkan backend downloads Shaderc and its DEPS through
# FetchContent, which the Nix sandbox blocks. These are the revisions from
# ggml/src/ggml-vulkan/cmake/shaderc/sources.json; postPatch fails when that
# file no longer lists them.
{
  fetchurl,
  lib,
  ollama-vulkan,
  python3,
  runCommand,
}:

let
  sources = {
    shaderc = {
      repo = "google/shaderc";
      rev = "b64fd42c4a2a9d501c47aca5d3571f7673a5e9cc";
      sha256 = "b0f73c2f50df5f24e78fae6d04f1e95131c65ea3ea13fd8998a317a5d632a51f";
    };
    glslang = {
      repo = "KhronosGroup/glslang";
      rev = "e1b562a8bed273a02f30b59b66a5d499793cede5";
      sha256 = "907174a24713c6202c146f164bf81783f1fbc79c8cb821a30f18f159eb980312";
    };
    spirv-tools = {
      repo = "KhronosGroup/SPIRV-Tools";
      rev = "ef96ed763b43b59b33b31b362f09a02b729fa1c9";
      sha256 = "82c62146083fd558735a3171cf97cfc47903ca7d368482e87f94bd44883c0f00";
    };
    spirv-headers = {
      repo = "KhronosGroup/SPIRV-Headers";
      rev = "04fd3caa1e8267e4d95c806cad901181728e1006";
      sha256 = "392f4801409aad9c4f1b77745f179952fd6264e4c8bd0fc1bc45dfa6807bf6d0";
    };
  };

  tarball =
    name:
    fetchurl {
      name = "${name}-${sources.${name}.rev}.tar.gz";
      url = "https://codeload.github.com/${sources.${name}.repo}/tar.gz/${sources.${name}.rev}";
      inherit (sources.${name}) sha256;
    };

  # Shaderc checkout with third_party/ populated, as GGML_VULKAN_SHADERC_SOURCE_DIR expects.
  shadercSource = runCommand "ggml-vulkan-shaderc-source" { } ''
    mkdir -p $out
    tar -xzf ${tarball "shaderc"} -C $out --strip-components=1
    ${lib.concatMapStrings
      (name: ''
        mkdir -p $out/third_party/${name}
        tar -xzf ${tarball name} -C $out/third_party/${name} --strip-components=1
      '')
      [
        "glslang"
        "spirv-tools"
        "spirv-headers"
      ]
    }
  '';

  vulkanCmake = "$TMPDIR/llama-cpp-src/ggml/src/ggml-vulkan/cmake";
in
ollama-vulkan.overrideAttrs (old: {
  # The nested Shaderc configure fails without a Python interpreter.
  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ python3 ];
  postPatch = (old.postPatch or "") + ''
    for sha256 in ${lib.concatMapStringsSep " " (source: source.sha256) (lib.attrValues sources)}; do
      grep -q "$sha256" ${vulkanCmake}/shaderc/sources.json || {
        echo "llama.cpp changed its Shaderc sources; update packages/ollama-vulkan.nix" >&2
        exit 1
      }
    done
    substituteInPlace ${vulkanCmake}/shaderc.cmake \
      --replace-fail \
        'set(GGML_VULKAN_SHADERC_SOURCE_DIR "" CACHE PATH' \
        'set(GGML_VULKAN_SHADERC_SOURCE_DIR "${shadercSource}" CACHE PATH'
  '';
})
