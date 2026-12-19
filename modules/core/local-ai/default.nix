# Optional local AI, all running on this computer:
#   - Ollama runs the chat models (GPU-accelerated per the host's GPU profile)
#   - Open WebUI is the chat page at http://localhost:8080
#   - SearXNG (private metasearch, http://127.0.0.1:8888) lets chats search
#     the web: click the globe ("Web Search") under the message box
#   - stable-diffusion.cpp + Z-Image-Turbo (Vulkan) draws pictures: click
#     "Image" under the message box (only with localAIImages = true)
#
# Host variables.nix:
#   localAI = true;          # chat + web search
#   localAIImages = true;    # also image generation (~6.7 GB of models)
#   localAIWebSearch = false;  # turn web search off
{
  config,
  pkgs,
  lib,
  host,
  profile,
  username,
  ...
}: let
  vars = import ../../../hosts/${host}/variables.nix;
  enable = vars.localAI or false;
  webSearch = enable && (vars.localAIWebSearch or true);
  images = enable && (vars.localAIImages or false);
  coding = enable && (vars.localAICoding or false);

  # Optional cloud models next to the local ones (OpenAI-compatible API, e.g.
  # DeepSeek). `keyFile` is a private file with `OPENAI_API_KEY=...`; it is
  # read when Open WebUI starts and never enters the Nix store.
  #   localAICloud = {
  #     baseUrl = "https://api.deepseek.com";
  #     keyFile = "/home/<you>/.config/open-webui/deepseek.env";
  #     models = ["deepseek-v4-pro" "deepseek-flash"];
  #     # optional: also in OpenCode (as its default), from a file that holds
  #     # just the key
  #     codingKeyFile = "/home/<you>/.config/deepseek/api-key";
  #   };
  cloud = vars.localAICloud or null;
  cloudModels =
    if cloud == null
    then []
    else cloud.models or [];

  # OpenCode (terminal coding agent) runs Qwen3-Coder 30B with a 32K context
  # window: coding agents send long instructions and whole files, and the
  # 8K default would cut them off. Ollama only takes num_ctx from a model
  # file, so this is a copy of the model with that one setting.
  coderBase = "qwen3-coder:30b";
  coderModel = "qwen3-coder-tltnix";
  coderModelfile = pkgs.writeText "qwen3-coder-tltnix.Modelfile" ''
    FROM ${coderBase}
    PARAMETER num_ctx 32768
  '';

  # Tools switched on in every new chat. With them on, the model decides by
  # itself when to search the web or draw (native tool calling).
  defaultFeatures = lib.optional webSearch "web_search" ++ lib.optional images "image_generation";
  systemPrompt = lib.concatStringsSep " " ([
      "Today is {{CURRENT_WEEKDAY}}, {{CURRENT_DATE}}."
    ]
    ++ lib.optional webSearch "Your training data is old, so you do not know what happened recently. You can search the internet with your web search tool: use it for news, current events, prices, schedules and anything that may have changed. Search results are current and are more reliable than your memory, especially for dates; when they say something happened today, it happened on the date above. Say which sources you used. Never claim you cannot access the internet or recent information."
    ++ lib.optional images "You can create pictures with your image generation tool when the user asks for an image.");

  accel =
    if lib.hasPrefix "nvidia" profile || profile == "amd-nvidia-hybrid"
    then "cuda"
    else if profile == "amd"
    then "rocm"
    else if profile == "intel"
    then "vulkan"
    else "cpu"; # vm

  package =
    {
      cuda = pkgs.ollama-cuda;
      rocm = pkgs.ollama-rocm;
      vulkan = pkgs.ollama-vulkan;
      cpu = pkgs.ollama;
    }.${
      accel
    };

  # Smaller default model when there is no fast GPU path.
  defaultModels =
    if accel == "cuda" || accel == "rocm"
    then ["qwen3:8b"]
    else ["qwen3:4b"];

  # Z-Image-Turbo (Apache-2.0): diffusion model, Qwen3-4B text encoder, VAE.
  hf = repo: file: sha256:
    pkgs.fetchurl {
      url = "https://huggingface.co/${repo}/resolve/main/${file}";
      inherit sha256;
      name = baseNameOf file;
    };
  zImage = hf "leejet/Z-Image-Turbo-GGUF" "z_image_turbo-Q4_K.gguf" "14b375ab4f226bc5378f68f37e899ef3c2242b8541e61e2bc1aff40976086fbd";
  zImageLlm = hf "unsloth/Qwen3-4B-Instruct-2507-GGUF" "Qwen3-4B-Instruct-2507-Q4_K_M.gguf" "3605803b982cb64aead44f6c1b2ae36e3acdb41d8e46c8a94c6533bc4c67e597";
  zImageVae = hf "Comfy-Org/Z-Image-Turbo" "split_files/vae/ae.safetensors" "afc8e28272cd15db3919bacdb6918ce9c1ed22e96cb12c4d5ed0fba823529e38";
in
  lib.mkIf enable (lib.mkMerge [
    {
      services.ollama =
        {
          enable = true;
          inherit package;
          # Pulled automatically in the background on service start.
          loadModels = (vars.localAIModels or defaultModels) ++ lib.optional coding coderBase;
          # Room for web search results in the conversation.
          environmentVariables.OLLAMA_CONTEXT_LENGTH = "8192";
        }
        # Consumer AMD cards ROCm doesn't list (e.g. RX 6600 = gfx1032) need
        # `rocmOverrideGfx = "10.3.0";` in variables.nix.
        // lib.optionalAttrs (accel == "rocm" && (vars.rocmOverrideGfx or null) != null) {
          rocmOverrideGfx = vars.rocmOverrideGfx;
        };

      services.open-webui = {
        enable = true;
        host = "127.0.0.1"; # this PC only
        port = 8080;
        environment = {
          OLLAMA_API_BASE_URL = "http://127.0.0.1:11434";
          WEBUI_AUTH = "False"; # single user, local only: no login screen
          # Settings below come from this file on every start, so they
          # survive restarts and stay in sync with the config.
          ENABLE_PERSISTENT_CONFIG = "False";
          DEFAULT_MODEL_METADATA = builtins.toJSON {defaultFeatureIds = defaultFeatures;};
          ANONYMIZED_TELEMETRY = "False";
          DO_NOT_TRACK = "True";
          SCARF_NO_ANALYTICS = "True";
        };
      };
    }

    (lib.mkIf (cloud != null) {
      services.open-webui = {
        environment = {
          ENABLE_OPENAI_API = "True";
          OPENAI_API_BASE_URL = cloud.baseUrl;
          # New chats start on the first cloud model.
          DEFAULT_MODELS = builtins.head cloudModels;
        };
        environmentFile = cloud.keyFile;
      };
    })

    {
      # Ollama models only get a system prompt from a saved model entry in
      # Open WebUI's database, so save one for each model after start-up:
      # today's date, the web search/image instructions, and the tools on
      # by default.
      systemd.services.open-webui-model-defaults = {
        description = "Apply TLTnix defaults to Open WebUI models";
        wantedBy = ["open-webui.service"];
        after = ["open-webui.service" "ollama-model-loader.service"];
        path = [pkgs.curl pkgs.jq];
        serviceConfig = {
          Type = "oneshot";
          DynamicUser = true;
          Restart = "on-failure";
          RestartSec = 30;
        };
        environment = {
          MODELS = lib.concatStringsSep " " ((vars.localAIModels or defaultModels) ++ cloudModels);
          META = builtins.toJSON {defaultFeatureIds = defaultFeatures;};
          PARAMS = builtins.toJSON {system = systemPrompt;};
        };
        script = ''
          url=http://127.0.0.1:8080
          for i in $(seq 1 60); do curl -sf -o /dev/null $url/health && break; sleep 2; done
          tok=$(curl -sf -X POST $url/api/v1/auths/signin -H 'Content-Type: application/json' \
                  -d '{"email":"","password":""}' | jq -r .token)
          [ -n "$tok" ] || { echo "no token"; exit 1; }
          for m in $MODELS; do
            body=$(jq -nc --arg id "$m" --argjson meta "$META" --argjson params "$PARAMS" \
                     '{id:$id, name:$id, base_model_id:null, meta:$meta, params:$params}')
            if curl -sf "$url/api/v1/models/model?id=$m" -H "Authorization: Bearer $tok" | jq -e .id >/dev/null; then
              curl -sf -X POST "$url/api/v1/models/model/update?id=$m" -H "Authorization: Bearer $tok" \
                -H 'Content-Type: application/json' -d "$body" >/dev/null && echo "updated $m"
            else
              curl -sf -X POST "$url/api/v1/models/create" -H "Authorization: Bearer $tok" \
                -H 'Content-Type: application/json' -d "$body" >/dev/null && echo "created $m"
            fi
          done
        '';
      };
    }

    (lib.mkIf coding {
      # Make the 32K-context copy once the base model has downloaded.
      systemd.services.ollama-coder-model = {
        description = "Create the TLTnix coding model (Qwen3-Coder, 32K context)";
        wantedBy = ["multi-user.target"];
        after = ["ollama-model-loader.service" "ollama.service"];
        requires = ["ollama.service"];
        environment = {
          OLLAMA_HOST = "127.0.0.1:11434";
          HOME = "/tmp"; # the ollama CLI panics without one
        };
        serviceConfig = {
          PrivateTmp = true;
          # simple, not oneshot: rebuilds must not wait for a 19 GB download
          Type = "simple";
          DynamicUser = true;
          Restart = "on-failure";
          RestartSec = 60;
        };
        script = ''
          # wait for the download (ollama-model-loader runs in the background)
          for i in $(seq 1 720); do
            ${config.services.ollama.package}/bin/ollama show ${coderBase} >/dev/null 2>&1 && break
            sleep 10
          done
          ${config.services.ollama.package}/bin/ollama create ${coderModel} -f ${coderModelfile}
        '';
      };

      home-manager.users.${username}.programs.opencode = lib.recursiveUpdate {
        enable = true;
        # Tools the agent can always run (pytest brings its own Python).
        extraPackages = [pkgs.python3Packages.pytest pkgs.python3 pkgs.git];
        # Standing instructions (~/.config/opencode/AGENTS.md).
        rules = ''
          # Working on this computer (TLTnix, based on NixOS)

          - This is NixOS. Do not use `pip install`, `npm install -g`, `apt`, or
            `sudo` to install tools: they fail or are blocked here.
          - Any missing command is available for one run with
            `nix shell nixpkgs#<package> -c <command>`, for example
            `nix shell nixpkgs#nodejs -c node app.js` or
            `nix shell nixpkgs#python3Packages.requests -c python script.py`.
          - Python tests: run `pytest -q` (already installed). Do not use
            `python -m pytest`.
          - Before saying a task is finished, run the tests and make sure they
            pass. If a test fails, read the error, fix the code or the test, and
            run the tests again.
          - Before editing a file, read its current contents. Make small edits
            and re-read the file if an edit fails.
          - Follow the user's spec exactly (argument names, formats, exit codes).
            Validate input strictly and store data in one normalized format.
        '';
        settings = {
          model = "ollama/${coderModel}";
          small_model = "ollama/${coderModel}";
          share = "disabled";
          update = "disable";
          provider.ollama = {
            npm = "@ai-sdk/openai-compatible";
            name = "Ollama (this computer)";
            options.baseURL = "http://127.0.0.1:11434/v1";
            models.${coderModel} = {
              name = "Qwen3-Coder 30B (local)";
              limit = {
                context = 32768;
                output = 8192;
              };
            };
          };
        };
      } (lib.optionalAttrs (cloud != null && cloud ? codingKeyFile) {
        # The cloud models in OpenCode too; the first one is the default.
        settings = {
          model = "cloud/${builtins.head cloudModels}";
          small_model = "cloud/${lib.last cloudModels}";
          provider.cloud = {
            npm = "@ai-sdk/openai-compatible";
            name = "Cloud (${cloud.baseUrl})";
            options = {
              baseURL = "${cloud.baseUrl}/v1";
              apiKey = "{file:${cloud.codingKeyFile}}";
            };
            models = lib.genAttrs cloudModels (m: {
              name = m;
              limit = {
                context = 128000;
                output = 8192;
              };
            });
          };
        };
      });
    })

    (lib.mkIf webSearch {
      services.searx = {
        enable = true;
        package = pkgs.searxng;
        environmentFile = "/var/lib/searx-secret/env";
        settings = {
          server = {
            bind_address = "127.0.0.1";
            port = 8888;
            secret_key = "$SEARX_SECRET_KEY";
            limiter = false; # only Open WebUI on this PC talks to it
            public_instance = false;
          };
          search.formats = ["html" "json"];
          # Brave returns redirect links SearXNG cannot resolve.
          engines = [
            {
              name = "brave";
              disabled = true;
            }
          ];
        };
      };
      # A random secret per machine, made once on first boot.
      systemd.services.searx-secret = {
        description = "Create the SearXNG secret key";
        wantedBy = ["multi-user.target"];
        before = ["searx-init.service"];
        requiredBy = ["searx-init.service"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          StateDirectory = "searx-secret";
          StateDirectoryMode = "0700";
        };
        script = ''
          f=/var/lib/searx-secret/env
          [ -s "$f" ] || { umask 077; echo "SEARX_SECRET_KEY=$(${pkgs.openssl}/bin/openssl rand -hex 32)" > "$f"; }
        '';
      };
      services.open-webui.environment = {
        ENABLE_WEB_SEARCH = "True";
        WEB_SEARCH_ENGINE = "searxng";
        SEARXNG_QUERY_URL = "http://127.0.0.1:8888/search?q=<query>";
        WEB_SEARCH_RESULT_COUNT = "4";
      };
    })

    (lib.mkIf images {
      # stable-diffusion.cpp's server, speaking the AUTOMATIC1111 API that
      # Open WebUI uses. Vulkan works on AMD, NVIDIA and Intel. The weights
      # wait in system RAM and only move to the GPU while drawing, so the
      # chat model and the image model can share one graphics card.
      systemd.services.sd-server = {
        description = "Local image generation (stable-diffusion.cpp, Z-Image-Turbo)";
        wantedBy = ["multi-user.target"];
        after = ["network.target"];
        serviceConfig = {
          ExecStart = lib.concatStringsSep " " [
            "${pkgs.stable-diffusion-cpp-vulkan}/bin/sd-server"
            "--listen-ip 127.0.0.1 --listen-port 7861"
            "--diffusion-model ${zImage}"
            "--llm ${zImageLlm}"
            "--vae ${zImageVae}"
            "--offload-to-cpu"
            "--vae-tiling" # decode in tiles: full-size decode does not fit on 8 GB cards
          ];
          DynamicUser = true;
          SupplementaryGroups = ["video" "render"];
          Restart = "on-failure";
          RestartSec = 10;
        };
      };
      # Open WebUI talks to this relay (7860), which unloads the chat model
      # from the GPU before passing image requests on to sd-server (7861).
      systemd.services.sd-vram-relay = {
        description = "Free GPU memory for image generation";
        wantedBy = ["multi-user.target"];
        after = ["sd-server.service" "ollama.service"];
        serviceConfig = {
          ExecStart = "${pkgs.python3}/bin/python3 -I ${./vram-relay.py}";
          DynamicUser = true;
          Restart = "on-failure";
        };
      };
      services.open-webui.environment = {
        ENABLE_IMAGE_GENERATION = "True";
        IMAGE_GENERATION_ENGINE = "automatic1111";
        AUTOMATIC1111_BASE_URL = "http://127.0.0.1:7860";
        # Z-Image-Turbo wants few steps and no CFG.
        AUTOMATIC1111_PARAMS = builtins.toJSON {cfg_scale = 1.0;};
        IMAGE_STEPS = "8";
        # 1024x1024 overflows 8 GB cards and takes ~6 min; 768x768 takes ~35 s.
        IMAGE_SIZE = "768x768";
      };
    })
  ])
