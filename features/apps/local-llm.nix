{
  environments = [ "nixos" ];

  # Downloaded models are large and can be fetched again, so they live in the cache tier.
  persistence.root.cache.directories = [ "/var/cache/llama-cpp" ];

  options =
    { lib, ... }:
    {
      model = {
        repo = lib.mkOption {
          type = lib.types.str;
          default = "HauhauCS/Qwen3.6-35B-A3B-Uncensored-HauhauCS-Aggressive";
          description = "Hugging Face repository that llama-server downloads the model from on first start.";
        };

        file = lib.mkOption {
          type = lib.types.str;
          default = "Qwen3.6-35B-A3B-Uncensored-HauhauCS-Aggressive-Q4_K_M.gguf";
          description = "GGUF file within the repository.";
        };
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8080;
        description = "TCP port for the llama-server HTTP API (OpenAI-compatible).";
      };

      allowedInterfaces = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Network interfaces on which the firewall allows inbound connections to llama-server.";
      };

      contextSize = lib.mkOption {
        type = lib.types.ints.positive;
        default = 32768;
        description = "Context window in tokens.";
      };

      cpuMoeLayers = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 0;
        description = ''
          Number of layers whose mixture-of-experts weights stay in system RAM (llama-server --n-cpu-moe).
          Raise it until the model fits in video memory; 0 keeps everything on the GPU.
        '';
      };

      settings = lib.mkOption {
        type = lib.types.attrs;
        default = { };
        description = "Extra llama-server arguments, merged over the defaults.";
      };
    };

  nixos =
    {
      cfg,
      lib,
      pkgs,
      ...
    }:
    {
      # Unfree CUDA builds are not on cache.nixos.org; the NixOS CUDA cache serves llama-cpp with CUDA.
      nix.settings = {
        substituters = [ "https://cache.nixos-cuda.org" ];
        trusted-public-keys = [ "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=" ];
      };

      users.users.llama-cpp = {
        isSystemUser = true;
        group = "llama-cpp";
      };
      users.groups.llama-cpp = { };

      services.llama-cpp = {
        enable = true;
        package = pkgs.llama-cpp.override { cudaSupport = true; };
        settings = {
          host = "0.0.0.0";
          inherit (cfg) port;
          hf-repo = cfg.model.repo;
          hf-file = cfg.model.file;
          ctx-size = cfg.contextSize;
          n-gpu-layers = 999;
          flash-attn = "on";
          jinja = true;
          # Sampling recommended by Qwen for Qwen3.6 in thinking mode.
          temp = 0.6;
          top-k = 20;
          top-p = 0.95;
        }
        // lib.optionalAttrs (cfg.cpuMoeLayers > 0) { n-cpu-moe = cfg.cpuMoeLayers; }
        // cfg.settings;
      };

      networking.firewall.interfaces = lib.genAttrs cfg.allowedInterfaces (_: {
        allowedTCPPorts = [ cfg.port ];
      });

      systemd.services.llama-cpp = {
        # The first start downloads the model from Hugging Face.
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        # A fixed user keeps the persisted model cache owned consistently across reboots.
        serviceConfig = {
          DynamicUser = lib.mkForce false;
          User = "llama-cpp";
          Group = "llama-cpp";
        };
      };
    };
}
