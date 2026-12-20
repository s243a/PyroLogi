#!/usr/bin/env bash
# espresso_c_bridge.sh - Bridge to the Berkeley Espresso C logic minimizer
#
# Two ways to call it:
#
#   espresso_c_bridge.sh --pla FILE [-o OUT]
#       Run espresso on a PLA file and write the minimized PLA to stdout
#       (or OUT). This is what core/prolog/algorithms/espresso_pla.pl calls.
#
#   espresso_c_bridge.sh 'EXPR' [-o OUT]
#   espresso_c_bridge.sh -f FILE [-o OUT]
#       Minimize a PyroLogi expression (operators ~ & v ==> <=>), for
#       example '(a & b) v (a & ~b)'. Needs swipl; the expression is turned
#       into a PLA by espresso_pla.pl, which calls this script with --pla.
#
# The espresso program is found on PATH, or set ESPRESSO=/path/to/espresso.
# Build it from source, for example https://github.com/classabbyamp/espresso-logic
# (cd espresso-src && make, then put bin/espresso on PATH).

set -euo pipefail

usage() {
    echo "Usage: $0 --pla FILE [-o OUT]" >&2
    echo "       $0 'EXPR' | -f FILE  [-o OUT]" >&2
}

ESPRESSO_BIN="${ESPRESSO:-espresso}"
PLA_FILE=""
EXPR=""
EXPR_FILE=""
OUTPUT_FILE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --pla)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            PLA_FILE="$2"; shift 2 ;;
        -f|--file)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            EXPR_FILE="$2"; shift 2 ;;
        -o|--output)
            [[ $# -ge 2 ]] || { usage; exit 2; }
            OUTPUT_FILE="$2"; shift 2 ;;
        -h|--help)
            usage; exit 0 ;;
        -*)
            echo "Error: unknown option $1" >&2; usage; exit 2 ;;
        *)
            EXPR="$1"; shift ;;
    esac
done

emit() {
    if [[ -n "$OUTPUT_FILE" ]]; then
        cat > "$OUTPUT_FILE"
    else
        cat
    fi
}

if [[ -n "$PLA_FILE" ]]; then
    if ! command -v "$ESPRESSO_BIN" > /dev/null 2>&1; then
        echo "Error: espresso not found (looked for '$ESPRESSO_BIN')" >&2
        echo "Install the Berkeley Espresso logic minimizer or set ESPRESSO" >&2
        exit 127
    fi
    if [[ ! -f "$PLA_FILE" ]]; then
        echo "Error: PLA file not found: $PLA_FILE" >&2
        exit 1
    fi
    # espresso writes the minimized cover to stdout; its -o flag picks the
    # output format (f, fd, fr, ...), not a file name.
    "$ESPRESSO_BIN" "$PLA_FILE" | emit
    exit "${PIPESTATUS[0]}"
fi

if [[ -n "$EXPR_FILE" ]]; then
    if [[ ! -f "$EXPR_FILE" ]]; then
        echo "Error: input file not found: $EXPR_FILE" >&2
        exit 1
    fi
    EXPR="$(cat "$EXPR_FILE")"
fi

if [[ -z "$EXPR" ]]; then
    echo "Error: no expression or PLA file given" >&2
    usage
    exit 2
fi

if ! command -v swipl > /dev/null 2>&1; then
    echo "Error: swipl not found; expression mode needs SWI-Prolog" >&2
    exit 127
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLA_MODULE="$SCRIPT_DIR/../prolog/algorithms/espresso_pla.pl"

# The expression is passed as an argument and parsed with term_string, so
# it is never spliced into Prolog source.
swipl -q -g espresso_pla:cli_minimize -t halt "$PLA_MODULE" -- "$EXPR" | emit
exit "${PIPESTATUS[0]}"
