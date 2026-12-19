#!/bin/bash
# espresso_c_bridge.sh - Bridge to C version of Espresso logic minimizer
# EXPERIMENTAL: not tested yet (needs a C Espresso binary).
# This script converts boolean expressions to PLA format, runs C Espresso, and converts back

# Check if espresso is installed
if ! command -v espresso &> /dev/null; then
    echo "Error: espresso command not found" >&2
    echo "Please install the Berkeley Espresso logic minimizer" >&2
    exit 1
fi

# Parse arguments
EXPR=""
INPUT_FILE=""
OUTPUT_FILE=""

while [[ $# -gt 0 ]]; do
    case $1 in
        -f|--file)
            INPUT_FILE="$2"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        *)
            EXPR="$1"
            shift
            ;;
    esac
done

# Get expression from file or command line
if [[ -n "$INPUT_FILE" ]]; then
    if [[ ! -f "$INPUT_FILE" ]]; then
        echo "Error: Input file not found: $INPUT_FILE" >&2
        exit 1
    fi
    EXPR=$(cat "$INPUT_FILE")
fi

if [[ -z "$EXPR" ]]; then
    echo "Error: No expression provided" >&2
    echo "Usage: $0 <expression> [--file/-f <input_file>] [--output/-o <output_file>]" >&2
    exit 1
fi

# Create temporary files
TEMP_DIR=$(mktemp -d)
PLA_INPUT="$TEMP_DIR/input.pla"
PLA_OUTPUT="$TEMP_DIR/output.pla"

# Clean up temporary files on exit
trap "rm -rf $TEMP_DIR" EXIT

# Convert expression to PLA format
function expr_to_pla() {
    local expr="$1"
    local pla_file="$2"
    
    # Count variables in the expression
    # This is a simplified approach - in a real implementation, we would parse the expression
    vars=$(echo "$expr" | grep -o '[a-zA-Z][a-zA-Z0-9_]*' | sort -u)
    var_count=$(echo "$vars" | wc -l)
    
    # Create a mapping of variables to indices
    var_indices=()
    index=0
    for var in $vars; do
        var_indices["$var"]=$index
        ((index++))
    done
    
    # Convert expression to conjunctive normal form (CNF)
    # This is a placeholder - in a real implementation, we would use a proper parser
    # For now, we'll just handle a simple Sum-of-Products form
    
    # Write PLA header
    echo ".i $var_count" > "$pla_file"
    echo ".o 1" >> "$pla_file"
    
    # Write variable names as comments
    echo "# Variables: $vars" >> "$pla_file"
    
    # Write PLA terms
    # This is a simplified approach for SOP expressions like (a and b) or (c and d)
    
    # Split on 'or' to get product terms
    IFS="or" read -ra terms <<< "$expr"
    
    for term in "${terms[@]}"; do
        # Remove parentheses and trim whitespace
        term=$(echo "$term" | sed 's/[()]//g' | xargs)
        
        # Create a PLA line with '-' for don't-care values
        line=$(printf -- "-%.0s" $(seq 1 $var_count))
        
        # Split the term on 'and' to get literals
        IFS="and" read -ra literals <<< "$term"
        
        for literal in "${literals[@]}"; do
            # Trim whitespace
            literal=$(echo "$literal" | xargs)
            
            # Check if this is a negated literal
            if [[ "$literal" == not* ]]; then
                # Extract variable name from not(var)
                var=$(echo "$literal" | sed 's/not(//' | sed 's/)//' | xargs)
                idx=${var_indices["$var"]}
                # Set to 0 for negated variable
                line=$(echo "$line" | sed "s/./0/$((idx+1))")
            else
                # It's a positive literal
                var=$literal
                idx=${var_indices["$var"]}
                # Set to 1 for positive variable
                line=$(echo "$line" | sed "s/./1/$((idx+1))")
            fi
        done
        
        # Add output column (always 1 for SOP)
        echo "$line 1" >> "$pla_file"
    done
    
    # Add PLA footer
    echo ".e" >> "$pla_file"
}

# Convert PLA format back to expression
function pla_to_expr() {
    local pla_file="$1"
    
    # Read variable names from comment
    vars=$(grep "^# Variables:" "$pla_file" | sed 's/# Variables: //')
    
    # Read PLA lines (skip header and footer)
    terms=""
    while read -r line; do
        # Skip header, footer, and comments
        if [[ "$line" == .* || "$line" == \#* ]]; then
            continue
        fi
        
        # Parse the PLA line
        input=${line% *}  # Remove the output column
        output=${line##* }  # Get the output column
        
        # Skip lines with output 0
        if [[ "$output" == "0" ]]; then
            continue
        fi
        
        # Convert PLA line to product term
        term=""
        index=0
        for var in $vars; do
            value=${input:$index:1}
            
            if [[ "$value" == "1" ]]; then
                # Positive literal
                if [[ -n "$term" ]]; then
                    term="$term and $var"
                else
                    term="$var"
                fi
            elif [[ "$value" == "0" ]]; then
                # Negative literal
                if [[ -n "$term" ]]; then
                    term="$term and not($var)"
                else
                    term="not($var)"
                fi
            fi
            
            ((index++))
        done
        
        # Add this term to the expression
        if [[ -n "$terms" ]]; then
            terms="$terms or ($term)"
        else
            terms="($term)"
        fi
    done < "$pla_file"
    
    echo "$terms"
}

# Convert expression to PLA
expr_to_pla "$EXPR" "$PLA_INPUT"

# Run Espresso
espresso -o "$PLA_OUTPUT" "$PLA_INPUT" > /dev/null

# Convert back to expression
result=$(pla_to_expr "$PLA_OUTPUT")

# Output result
if [[ -n "$OUTPUT_FILE" ]]; then
    echo "$result" > "$OUTPUT_FILE"
else
    echo "$result"
fi

exit 0