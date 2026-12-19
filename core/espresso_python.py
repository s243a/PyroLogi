#!/usr/bin/env python3
"""
espresso_python.py - Python interface for Espresso logic minimization using PyEDA

EXPERIMENTAL: not tested yet (needs pyeda). Kept from the June 2025 experimental folder.
"""

import sys
import argparse
from pyeda.inter import expr, espresso_exprs

def parse_boolean_expr(expr_str):
    """Convert a text boolean expression to PyEDA format"""
    # Replace operators with PyEDA syntax
    expr_str = expr_str.replace("and", "&")
    expr_str = expr_str.replace("or", "|")
    expr_str = expr_str.replace("not", "~")
    
    # Create PyEDA expression
    return expr(expr_str)

def minimize_expr(expr_str):
    """Minimize a boolean expression using PyEDA's Espresso"""
    try:
        # Parse the expression
        expression = parse_boolean_expr(expr_str)
        
        # Minimize using Espresso
        minimized = espresso_exprs(expression)
        
        # Convert back to string format
        result = str(minimized)
        
        # Replace PyEDA syntax with original syntax
        result = result.replace("&", "and")
        result = result.replace("|", "or")
        result = result.replace("~", "not")
        
        return result
    except Exception as e:
        return f"Error: {e}"

def main():
    """Main function for command-line usage"""
    parser = argparse.ArgumentParser(description='Minimize Boolean expressions with Espresso.')
    parser.add_argument('expression', nargs='?', help='Boolean expression to minimize')
    parser.add_argument('--file', '-f', help='Read expression from file')
    parser.add_argument('--output', '-o', help='Write result to file')
    
    args = parser.parse_args()
    
    # Get expression from command-line or file
    if args.file:
        try:
            with open(args.file, 'r') as f:
                expr_str = f.read().strip()
        except Exception as e:
            print(f"Error reading file: {e}", file=sys.stderr)
            return 1
    elif args.expression:
        expr_str = args.expression
    else:
        print("Error: No expression provided", file=sys.stderr)
        parser.print_help()
        return 1
    
    # Minimize the expression
    result = minimize_expr(expr_str)
    
    # Output to file or stdout
    if args.output:
        try:
            with open(args.output, 'w') as f:
                f.write(result)
        except Exception as e:
            print(f"Error writing to file: {e}", file=sys.stderr)
            return 1
    else:
        print(result)
    
    return 0

if __name__ == "__main__":
    sys.exit(main())