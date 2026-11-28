# patch-ear. Config is data/patch-ear.toml. Sources name their origins (NAS folders, zips); audio is read through the shared
# patch-press cache, which is why every recipe that reads audio runs with the press extra (patch_ear.origin).
# Every recipe asks for BOTH extras: `uv run --extra X` syncs the venv to exactly X, so recipes asking for different
# extras would uninstall each other's (torch included) on every switch. The MCP launch configs do the same.

set shell := ["bash", "-uc"]

# Recipes taking extra args pass them as "$@" ([positional-arguments]): each arg stays one word, so ids and
# source names with spaces or quotes survive (`just descriptors --ids "plugins:Diva/4 DREAM SYNTH/MK_Planet_Uranus"`).

default:
    @just --list

[doc('Web UI on http://127.0.0.1:8765 (config: data/patch-ear.toml)')]
serve port="8765":
    uv run --extra clap --extra press patch-ear serve --port {{port}}

[doc('Measure sources and update the catalogue (extra args -> patch-ear analyze, e.g. --source X --force)')]
[positional-arguments]
analyze *args:
    uv run --extra clap --extra press patch-ear analyze "$@"

[doc('Embed audition files with CLAP (experimental; category optional)')]
[positional-arguments]
embed *args:
    uv run --extra clap --extra press patch-ear embed "$@"

[doc('Mood and use-case tags from the CLAP embeddings (run after every embed)')]
[positional-arguments]
moods *args:
    uv run --extra clap --extra press patch-ear moods "$@"

# Claude Desktop starts with a minimal PATH, so find uv here. stdout is the MCP channel: nothing may print to it (the @ hides the echo).
[doc('MCP server on stdio (what Claude Desktop launches; includes the clap extra for search_by_description)')]
mcp:
    @PATH="$HOME/.local/bin:$PATH" uv run --extra clap --extra press patch-ear-mcp

# Trained mood + perceptual timbre scores (Essentia, AudioCommons timbral_models). Separate env (same Python 3.14 as patch-ear) so essentia's TensorFlow stays out of the torch/CLAP env.
[doc('One-time: build the sidecar env (sidecar/.venv). Models are in data/essentia-models')]
sidecar-setup:
    cd sidecar && uv venv --python 3.14 .venv
    cd sidecar && uv pip install --python .venv/bin/python 'essentia-tensorflow>=2.1b6.dev1438' scikit-learn scipy soundfile librosa pyloudnorm numpy
    cd sidecar && uv pip install --python .venv/bin/python --no-deps timbral_models

[doc('Score every catalogue sound with the sidecar (extra args: --limit N, --category Kick, --no-timbre, --force)')]
[positional-arguments]
descriptors *args:
    PATCH_EAR_HOME=$PWD/data sidecar/.venv/bin/python sidecar/descriptors.py "$@"
