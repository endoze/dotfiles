{ pkgs, lib, ... }:

# --device nvidia.com/gpu=all needs the CDI spec from the system nvidia module.
let
  images = {
    vllm = "docker.io/vllm/vllm-openai:v0.32.0";
    axolotl = "docker.io/axolotlai/axolotl:0.21.0";
    # 89- is the Ada (sm_89) build, matching the 4090
    tei = "ghcr.io/huggingface/text-embeddings-inference:89-1.9.4";
  };

  # Persistent HOME keeps Triton/torch compile caches between runs.
  mkGpuWrapper = name: text: pkgs.writeShellApplication {
    inherit name;
    runtimeInputs = [ pkgs.docker pkgs.coreutils ];
    text = ''
      cache="''${XDG_CACHE_HOME:-$HOME/.cache}"
      hf="$cache/huggingface"
      home="$cache/llm-lab/home"
      mkdir -p "$hf" "$home"

      # Ollama keeps models resident in VRAM until OLLAMA_KEEP_ALIVE expires,
      # which starves vLLM's up-front allocation and training runs alike.
      if systemctl --user is-active --quiet ollama; then
        echo "warning: ollama is running and may be holding VRAM (systemctl --user stop ollama)" >&2
      fi

      tty=()
      if [ -t 0 ] && [ -t 1 ]; then tty=(-t); fi

      gpu_run=(
        docker run --rm -i "''${tty[@]}"
        --device nvidia.com/gpu=all
        --ipc=host
        --user "$(id -u):$(id -g)"
        -e HOME=/home/llm -v "$home:/home/llm"
        -e HF_HOME=/hf -e HF_TOKEN -v "$hf:/hf"
        -v "$PWD:/work" -w /work
      )

      ${text}
    '';
  };

  # Arguments go to `vllm serve`, e.g. `vllm-serve Qwen/Qwen3-8B`.
  vllm-serve = mkGpuWrapper "vllm-serve" ''
    exec "''${gpu_run[@]}" --name vllm -p 127.0.0.1:8000:8000 ${images.vllm} "$@"
  '';

  # The upstream venv lives under /root (mode 0700), so it can't start as a
  # non-root user. This local image opens /root up.
  axolotlLocal = "llm-lab/axolotl:${lib.last (lib.splitString ":" images.axolotl)}";

  # The working directory mounts at /work: `axolotl train /work/configs/stage1.yml`.
  axolotl = mkGpuWrapper "axolotl" ''
    if ! docker image inspect ${axolotlLocal} >/dev/null 2>&1; then
      printf 'FROM %s\nRUN chmod 0755 /root\n' ${images.axolotl} \
        | docker build -q -t ${axolotlLocal} - >/dev/null
    fi
    exec "''${gpu_run[@]}" ${axolotlLocal} axolotl "$@"
  '';

  # Skips entrypoint.sh: the CDI-mounted nvidia-smi can't run in the image, so
  # it misreads the driver as old and loads CUDA 12.9 compat libs that break
  # on a CUDA 13 driver.
  tei-serve = mkGpuWrapper "tei-serve" ''
    exec "''${gpu_run[@]}" --name tei -p 127.0.0.1:8081:8080 \
      -e PORT=8080 -e HUGGINGFACE_HUB_CACHE=/hf/hub \
      --entrypoint text-embeddings-router \
      ${images.tei} "$@"
  '';
in
{
  home.packages = [
    vllm-serve
    axolotl
    tei-serve
  ];
}
