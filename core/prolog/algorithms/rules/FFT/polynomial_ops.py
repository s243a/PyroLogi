"""
polynomial_ops.py - Polynomial operations for Reed-Muller computations
"""
import numpy as np
import scipy.sparse as sp

def conv_mod2(a, b):
    """Convolution modulo 2."""
    return np.mod(np.convolve(a, b), 2).tolist()

def fft_multiply(a, b):
    """FFT-based polynomial multiplication modulo 2."""
    
    # Calculate sizes
    len_a, len_b = len(a), len(b)
    result_len = len_a + len_b - 1
    
    # Find next power of 2
    n = 1
    while n < result_len:
        n *= 2
    
    # Pad arrays
    padded_a = a + [0] * (n - len_a)
    padded_b = b + [0] * (n - len_b)
    
    # Convert to numpy and do FFT
    arr_a = np.array(padded_a, dtype=complex)
    arr_b = np.array(padded_b, dtype=complex)
    
    fft_a = np.fft.fft(arr_a)
    fft_b = np.fft.fft(arr_b)
    
    product = fft_a * fft_b
    inverse = np.fft.ifft(product)
    
    # Convert back
    real = np.real(inverse)
    rounded = np.round(real).astype(int)
    mod = np.mod(rounded, 2)
    
    return mod[:result_len].tolist()

def elementwise_multiply_mod2(a, b):
    """Elementwise multiplication modulo 2."""
    return np.mod(np.multiply(a, b), 2).tolist()

# For future sparse tensor operations
class SparseTensorOps:
    """Operations on sparse tensors for Reed-Muller computations."""
    
    def __init__(self):
        self.tensors = {}
    
    def create_sparse(self, name, data, shape):
        """Create and store a sparse tensor."""
        arr = np.array(data).reshape(shape)
        self.tensors[name] = sp.csr_matrix(arr)
        return f"Created sparse tensor '{name}' with shape {shape}"
    
    def get_tensor(self, name):
        """Get tensor as dense array for inspection."""
        if name in self.tensors:
            return self.tensors[name].toarray().tolist()
        return None
    
    def sparse_contract(self, name1, name2, axes):
        """Contract two sparse tensors."""
        import numpy as np
        
        if name1 not in self.tensors or name2 not in self.tensors:
            raise ValueError(f"Tensor not found")
        
        # For now, convert to dense for contraction
        # In practice, would use sparse-specific algorithms
        dense1 = self.tensors[name1].toarray()
        dense2 = self.tensors[name2].toarray()
        
        result = np.tensordot(dense1, dense2, axes)
        return result.tolist()

# Singleton instance
_sparse_ops = None

def get_sparse_ops():
    """Get or create the sparse operations singleton."""
    global _sparse_ops
    if _sparse_ops is None:
        _sparse_ops = SparseTensorOps()
    return _sparse_ops