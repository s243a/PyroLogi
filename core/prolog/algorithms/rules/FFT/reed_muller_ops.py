"""
reed_muller_ops.py - Operations specific to Reed-Muller codes and Boolean functions
"""

def boolean_multiply_polynomials(poly1, poly2):
    """
    Multiply two polynomials over GF(2).
    
    Args:
        poly1, poly2: Lists of coefficients (0 or 1)
    
    Returns:
        List of coefficients of the product
    """
    import numpy as np
    return np.mod(np.convolve(poly1, poly2), 2).tolist()

def anf_to_truth_table(anf_coeffs, num_vars):
    """
    Convert ANF coefficients to truth table.
    Uses the Reed-Muller transform.
    """
    import numpy as np
    
    n = 2 ** num_vars
    if len(anf_coeffs) != n:
        raise ValueError(f"Expected {n} coefficients for {num_vars} variables")
    
    # Create Reed-Muller matrix
    rm_matrix = np.ones((n, n), dtype=int)
    for i in range(n):
        for j in range(n):
            # Check if j is a subset of i (in binary representation)
            if (i & j) != j:
                rm_matrix[i, j] = 0
    
    # Apply transform
    truth_table = np.mod(rm_matrix @ np.array(anf_coeffs), 2)
    return truth_table.tolist()

def truth_table_to_anf(truth_table):
    """
    Convert truth table to ANF coefficients.
    Inverse Reed-Muller transform.
    """
    import numpy as np
    
    n = len(truth_table)
    num_vars = int(np.log2(n))
    
    if 2 ** num_vars != n:
        raise ValueError("Truth table length must be a power of 2")
    
    # Create Reed-Muller matrix (same as above)
    rm_matrix = np.ones((n, n), dtype=int)
    for i in range(n):
        for j in range(n):
            if (i & j) != j:
                rm_matrix[i, j] = 0
    
    # Apply inverse transform (same matrix over GF(2))
    anf_coeffs = np.mod(rm_matrix @ np.array(truth_table), 2)
    return anf_coeffs.tolist()

def evaluate_anf(anf_coeffs, input_values):
    """
    Evaluate ANF polynomial at given input values.
    
    Args:
        anf_coeffs: List of ANF coefficients
        input_values: List of binary input values
    
    Returns:
        Binary output value
    """
    num_vars = len(input_values)
    n = 2 ** num_vars
    
    if len(anf_coeffs) != n:
        raise ValueError(f"Expected {n} coefficients for {num_vars} variables")
    
    result = 0
    for i, coeff in enumerate(anf_coeffs):
        if coeff:
            # Check which variables are in this monomial
            monomial_value = 1
            for j in range(num_vars):
                if i & (1 << j):
                    monomial_value *= input_values[j]
            result ^= monomial_value
    
    return result

class BooleanFunction:
    """
    Represents a Boolean function with various representations.
    """
    
    def __init__(self, truth_table=None, anf_coeffs=None, num_vars=None):
        """Initialize from either truth table or ANF coefficients."""
        if truth_table is not None:
            self.truth_table = truth_table
            self.num_vars = int(np.log2(len(truth_table)))
            self.anf_coeffs = truth_table_to_anf(truth_table)
        elif anf_coeffs is not None and num_vars is not None:
            self.anf_coeffs = anf_coeffs
            self.num_vars = num_vars
            self.truth_table = anf_to_truth_table(anf_coeffs, num_vars)
        else:
            raise ValueError("Provide either truth_table or (anf_coeffs, num_vars)")
    
    def evaluate(self, inputs):
        """Evaluate the function at given inputs."""
        return evaluate_anf(self.anf_coeffs, inputs)
    
    def multiply(self, other):
        """Multiply with another Boolean function (AND operation)."""
        # For now, simple truth table multiplication
        import numpy as np
        new_tt = np.mod(np.array(self.truth_table) * np.array(other.truth_table), 2)
        return BooleanFunction(truth_table=new_tt.tolist())
    
    def add(self, other):
        """Add another Boolean function (XOR operation)."""
        import numpy as np
        new_tt = np.mod(np.array(self.truth_table) + np.array(other.truth_table), 2)
        return BooleanFunction(truth_table=new_tt.tolist())
    
    def __repr__(self):
        return f"BooleanFunction(num_vars={self.num_vars}, anf={self.anf_coeffs})"

# Sparse Boolean tensor operations (for future)
class SparseBooleanTensor:
    """
    Sparse representation of Boolean-valued tensors.
    Only stores positions where value is 1.
    """
    
    def __init__(self, shape, ones_positions=None):
        self.shape = shape
        self.ones = set(ones_positions) if ones_positions else set()
    
    def get(self, position):
        """Get value at position (0 or 1)."""
        return 1 if tuple(position) in self.ones else 0
    
    def set(self, position, value):
        """Set value at position."""
        pos_tuple = tuple(position)
        if value:
            self.ones.add(pos_tuple)
        else:
            self.ones.discard(pos_tuple)
    
    def contract(self, other, axes):
        """
        Contract with another sparse Boolean tensor.
        This is a placeholder for the complex operation.
        """
        # TODO: Implement efficient sparse Boolean tensor contraction
        pass