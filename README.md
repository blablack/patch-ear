# patch-ear

patch-ear measures the **character** of sounds (synth presets, multisamples, drum kits, loops, textures) and keeps the
measurements in a SQLite catalogue that an AI assistant can query through an MCP server. The point is to answer questions
like "a clean bass and a saturated bass" or "a calm pad that sits under other instruments" from **measured audio**, not
from preset names, and to give a link where the shortlist can be heard before anyone decides.

It is part of the [patch-press](https://github.com/blablack/patch-press) workspace: plugin presets and sample-library maps are read
through patch-press's own adapters, so patch-ear hears what patch-press would export.

The numbers shortlist; your ears decide. Most measures have been checked by ear only partly (see "How far to trust it").

## Install

Needs [uv](https://docs.astral.sh/uv/) and [just](https://github.com/casey/just).

```sh
uv sync --extra clap --extra press   # always pass both: `uv run --extra X` syncs the venv to exactly X
just sidecar-setup                   # optional, one-time: a separate env for the trained mood/timbre scores
```

- `press`: reading patch-press configs (plugin presets rendered one note at a time, Kontakt/SFZ/Bitwig maps). Needs the
  sibling `../patch-press` checkout.
- `clap`: the LAION-CLAP audio-text model (CPU torch, about 1.3 GB with the model; downloaded from Hugging Face on first use).

## Configure

patch-ear keeps its state in one folder: `$PATCH_EAR_HOME`, else `./data`. Its `patch-ear.toml` lists the sources
(`$PATCH_EAR_CONFIG` points elsewhere). Start from `patch-ear.example.toml`, or run `just serve` and use the web UI,
which writes the file.

A source declares its shape; patch-ear does not guess it:

| type | what it is |
|---|---|
| `multisample` | one folder = one preset, files named by note |
| `filename` | several presets in one folder, `<patch>-<midi>_<note>.wav` |
| `oneshots` | one file = one sound |
| `loops` | one file = one loop |
| `machine` | a drum machine's pre-made kits: one row per kit plus one per role (kick, snare, clap, hat, tom, cymbal) |
| `kit`, `drumkit` | folders of hits (`kit`: each subfolder is a kit; `drumkit`: each folder of hits is a kit): rows as for `machine`, measured on the loudest velocity layer of each instrument when the files are named `..._V<n>_RR<n>` |
| `press` | a patch-press Configs tree: plugin presets, Kontakt/SFZ/Bitwig maps, wavetables |
| `library` | a folder of mixed content, told apart per folder (does not filter anything; prefer the explicit types) |

Paths can be folders, zips, or folders inside a zip (`.../Pack.zip/Pack/Loops`); audio is fetched through the shared
patch-press cache only when it is read. `exclude = [...]` drops folders or files by name (fnmatch).

## Run

```sh
just analyze                     # measure new or changed sounds (incremental); --source X, --force
just embed                       # CLAP audio embeddings of each sound's audition file
just moods                       # mood and use-case tags from the embeddings (run after every embed)
just descriptors --shard 0/3     # trained mood/timbre scores (sidecar; run the 3 shards in parallel)
just serve                       # web UI on http://127.0.0.1:8765: sources, analysis progress, browse and listen
```

Terminal queries: `uv run --extra clap --extra press patch-ear search bass --sort grit --filter centroid_hz::400`,
`... patch-ear text "a glassy bell pad" Pad`, `... patch-ear contrast --pos "an acoustic drum kit" --neg "a drum machine" Drum`.

## Claude Desktop (MCP)

Add the server to `claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "patch-ear": {
      "command": "uv",
      "args": ["--directory", "/abs/path/to/patch-ear", "run", "--extra", "clap", "--extra", "press", "patch-ear-mcp"],
      "env": { "PATCH_EAR_HOME": "/abs/path/to/the/home/folder" }
    }
  }
}
```

Restart Claude Desktop after changing it, and after a big analysis run (the server reads the catalogue as it is).
Claude Desktop starts with a minimal PATH: if `uv` is not found, give its absolute path as `command`.

### Tools

| tool | what it does |
|---|---|
| `list_categories` | categories, libraries and tags with counts, and every sortable measurement name |
| `search_patches` | rank sounds within a category (or tag, library) by a measurement, with filters and mood/use tags |
| `describe_patch` | the full card for one sound: raw values, percentiles in its category, labels, scores |
| `compare_patches` | 2-8 sounds side by side |
| `similar_to` | nearest sounds by the hand-built measurements |
| `sounds_like` | nearest sounds by the CLAP audio embedding (overall timbre, genre, feel) |
| `sounds_like_file` | nearest catalogue sounds to an audio file that is not in the catalogue (a reference clip) |
| `search_by_description` | rank sounds against one free-text description |
| `score_prompt` | rank sounds along a contrast of descriptions (`positive` minus `negative`); much steadier than one phrase |
| `listen_link` | a page to hear a shortlist (served by the web UI, started if needed) |
| `save_note`, `list_notes`, `get_palette` | remember the user's verdicts and picks (in `notes.db`, separate from the catalogue) |

## What the numbers mean

**Percentiles are per category.** "Gritty" means gritty among basses, or among kicks. Compare scores only within one
category.

**Scores** (0-100, percentile within the category):
- `grit`: noise and energy above 2 kHz (distortion, saturation, buzz).
- `weight`: low-end share and a low spectral centroid (heavy and dark vs light and bright).
- `intensity`: calm to aggressive, from the trained arousal and aggressive-mood scores. Coarse bands, not a fine ranking.

**Measurements** (raw values, on the first 8 s of the audition sound):
- time and dynamics: `duration_s`, `attack_s`, `decay_s`, `sustain_db`, `rms_db`, `crest_db`;
- spectrum (loudness-weighted): `centroid_hz`, `rolloff_hz`, `low_ratio` (<150 Hz), `hi_ratio` (>2 kHz), `flatness`, `zcr`;
- pitch and harmonics: `f0_hz`, `pitch_clarity`, `inharmonic_ratio`, `harm_tilt_db` (meaningless for unpitched sounds);
- modulation: `roughness` (fast beating, 20-150 Hz), `lfo_rate_hz` and `lfo_depth` (slow pulsing);
- `timbre_movement` (how much the brightness wanders), `side_mid_db` (stereo width).

**Register** (presets measured at several notes only: multisamples and plugin presets are measured at a reference note
and an octave either side, and their character is the median of the three):
- `bright_tracking`: octaves the brightness rises per octave played (about 1 follows the pitch, about 0 a fixed filter,
  above 1 opens up higher);
- `register_level_db`: level change per octave played (negative = the top is thinner);
- `sampled_range_st`: semitones between a multisample's lowest and highest sample.

**Labels** (words on every result):

| label | rule |
|---|---|
| gritty / mid-grit / clean | grit percentile >= 75 / between / <= 25 |
| heavy/dark / mid-weight / light/bright | weight percentile >= 75 / between / <= 25 |
| unpitched | pitch clarity < 0.3 (no tracked pitch) |
| noisy / tonal | flatness percentile >= 80 / <= 20 (pitched sounds) |
| inharmonic | energy off the harmonic series >= 30 % on a clearly pitched sound (bells, metal, FM) |
| harmonically rich | upper harmonics as loud as the lower ones or louder |
| rough | roughness >= 0.2 |
| pulsing N Hz | a slow amplitude pulse of at least 10 % depth |
| evolving | timbre movement >= 0.5 on a sound of 1 s or more |
| sustains / decays fast | sustain within 3 dB of the peak / decay under 0.5 s |
| mono / stereo / wide | side vs mid below -40 dB / between / above -12 dB |
| short / medium / long | under 1 s / between / 4 s or more |

Time-based labels are skipped for single-cycle wavetables (`type:wavetable`).

**Mood and use tags** (`mood`, `use`): zero-shot from the CLAP embeddings, relative to the sound's own category. A
proposal, not a verdict.

**Trained scores** (from the sidecar; models trained on listener-labelled music and sound effects): `arousal`, `valence`,
`mood_*` probabilities, `timbre_*` (hardness, depth, brightness, roughness, warmth, sharpness, boominess). Best on loops
and musical sounds; on single hits, rank within the category. The `search_patches` description says which ones are
informative and which are not.

## How far to trust it

- Checked against listening: grit and weight on basses (at the extremes), roughness on basses (extremes), intensity in
  coarse bands. Everything else was checked only on names or not at all.
- The audio-text tags and contrasts hear broad character (genre, acoustic vs electronic, warm vs cold), not fine detail.
- The register dimensions are new and not ear-validated.
- There is no test suite; confidence comes from smoke checks on known sounds.
