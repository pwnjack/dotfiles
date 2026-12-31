#!/bin/bash
# The one place a palette is generated: wall.sh and install.sh call this,
# and neither names matugen. Options in <config>/options/: theme-scheme
# (scheme-tonal-spot), theme-contrast (0), theme-prefer (saturation).
# Matugen renders no templates, running --dry-run --json hex in a scratch cwd.
# --fallback-color is the fallback palette's seed for flat/near-grey images.
# Measurements with scripts/theming/score-palettes.py found custom ANSI colours
# derived from the chosen scheme/contrast lose red/green identity or readability.
# Keep them tonal-spot at standard contrast;
# surfaces and semantic roles still follow the chosen scheme and contrast.
# The 30-second matugen timeout applies to each pass independently.
# On failure nothing is replaced; conversion finishes before publication.
# --previews <image> publishes nothing: it prints one JSON object with, for
# every scheme, the background, foreground, accent and accentText the panel's
# palette tiles show, at the chosen contrast. The image is read once, for its
# source colour; matugen gives the same palette from that colour as from the image.
set -euo pipefail

if ! command -v matugen >/dev/null 2>&1; then
    echo 'generate-palette: matugen is not installed' >&2
    exit 1
fi
previews=false
if [ "${1:-}" = --previews ]; then
    previews=true
    shift
fi
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ] || { "$previews" && [ "$#" -ne 1 ]; }; then
    echo 'Usage: generate-palette.sh <image> [out-dir] | --previews <image>' >&2
    exit 1
fi
config="${XDG_CONFIG_HOME:-$HOME/.config}"
image=$1
default_out="${XDG_CACHE_HOME:-$HOME/.cache}/wal"
out="${2:-$default_out}"
# Matugen runs elsewhere, so relative paths must be resolved before cd.
[[ "$image" = /* ]] || image="$PWD/$image"
[[ "$config" = /* ]] || config="$PWD/$config"
[[ "$out" = /* ]] || out="$PWD/$out"
scratch=''
stage=''
trap 'rm -rf -- "$scratch" "$stage"' EXIT
trap 'echo "generate-palette: palette generation failed" >&2; exit 1' ERR

here="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=scripts/lib/options.sh
. "$here/../lib/options.sh"
# shellcheck source=scripts/theming/palette.sh
. "$here/palette.sh"
read_option() {
    local name=$1 default=$2 pattern=$3 value
    value=$(option "$config/options/$name" "$default")
    if [[ "$value" =~ $pattern ]]; then
        printf '%s' "$value"
    else
        printf 'generate-palette: invalid %s; using %s\n' "$config/options/$name" "$default" >&2
        printf '%s' "$default"
    fi
}
schemes=(content expressive fidelity fruit-salad monochrome neutral rainbow tonal-spot vibrant)
scheme=$(read_option theme-scheme scheme-tonal-spot "^scheme-($(IFS='|'; printf '%s' "${schemes[*]}"))\$")
contrast=$(read_option theme-contrast 0 '^-?(0(\.[0-9]+)?|1(\.0+)?)$')
prefer=$(read_option theme-prefer saturation '^(darkness|lightness|saturation|less-saturation|value|closest-to-fallback)$')

scratch=$(mktemp -d)
generate_json() {
    local pass_scheme=$1 pass_contrast=$2 target=$3
    if ! (cd "$scratch" && timeout -k 5 "${GENERATE_TIMEOUT:-30}" matugen image "$image" -c "$config/matugen/config.toml" \
        -m dark -t "$pass_scheme" --contrast "$pass_contrast" --prefer "$prefer" \
        --fallback-color '#6097a1' --dry-run --json hex -q > "$target"); then
        echo "generate-palette: matugen failed for $image ($pass_scheme, contrast $pass_contrast)" >&2
        return 1
    fi
}
if "$previews"; then
    command -v jq >/dev/null 2>&1 || { echo 'generate-palette: jq is not installed' >&2; exit 1; }
    generate_json scheme-tonal-spot 0 "$scratch/source.json"
    source_color=$(jq -er '.colors.source_color.dark.color | select(test("^#[0-9a-fA-F]{6}$"))' "$scratch/source.json")
    for name in "${schemes[@]}"; do
        (cd "$scratch" && timeout -k 5 "${GENERATE_TIMEOUT:-30}" matugen color hex "$source_color" \
            -c "$config/matugen/config.toml" -m dark -t "scheme-$name" --contrast "$contrast" \
            --dry-run --json hex -q > "scheme-$name.json")
    done
    jq -ecn '[inputs | {key: (input_filename | sub("^.*/"; "") | sub("\\.json$"; "")), value: (.colors | {
        background: .surface.dark.color, foreground: .on_surface.dark.color,
        accent: .primary.dark.color, accentText: .on_primary.dark.color} | map_values(ascii_downcase))}]
        | from_entries' "$scratch"/scheme-*.json
    exit 0
fi
generate_json "$scheme" "$contrast" "$scratch/matugen.json"
ansi_args=()
if [[ "$scheme" != scheme-tonal-spot || ! "$contrast" =~ ^-?0(\.0+)?$ ]]; then
    generate_json scheme-tonal-spot 0 "$scratch/ansi.json"
    ansi_args=("$scratch/ansi.json")
fi
mkdir -p -- "$out"
stage=$(mktemp -d "$out/.generate.XXXXXX")
if ! bash "$config/scripts/theming/matugen-to-wal.sh" "$scratch/matugen.json" "$stage" ${ansi_args[@]+"${ansi_args[@]}"}; then
    echo 'generate-palette: palette conversion failed' >&2
    exit 1
fi
# Standalone generation shares wall.sh's publication lock. Its explicit
# staging directory must never take the lock that wall.sh already holds.
if [ "$out" -ef "$default_out" ]; then
    exec 9>"$out/wallpaper.lock"
    flock -w 30 9 || { echo 'generate-palette: timed out waiting for wallpaper.lock' >&2; exit 1; }
fi
if ! wal_publish "$stage" "$out"; then
    echo 'generate-palette: palette publication failed' >&2
    exit 1
fi
