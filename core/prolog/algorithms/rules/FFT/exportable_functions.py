"""
exportable_functions.py - Functions designed to be extracted and used standalone

These functions import their dependencies internally so they can be
extracted from the module and still work independently.
"""

def standalone_conv_mod2(a, b):
    """Self-contained convolution modulo 2."""
    import numpy as np
    return np.mod(np.convolve(a, b), 2).tolist()

def standalone_fft_multiply(a, b):
    """Self-contained FFT multiplication."""
    import numpy as np
    
    len_a, len_b = len(a), len(b)
    result_len = len_a + len_b - 1
    
    n = 1
    while n < result_len:
        n *= 2
    
    padded_a = a + [0] * (n - len_a)
    padded_b = b + [0] * (n - len_b)
    
    arr_a = np.array(padded_a, dtype=complex)
    arr_b = np.array(padded_b, dtype=complex)
    
    fft_a = np.fft.fft(arr_a)
    fft_b = np.fft.fft(arr_b)
    
    product = fft_a * fft_b
    inverse = np.fft.ifft(product)
    
    real = np.real(inverse)
    rounded = np.round(real).astype(int)
    mod = np.mod(rounded, 2)
    
    return mod[:result_len].tolist()

def create_sparse_contractor(preprocess_config=None):
    """
    Factory function that returns a configured tensor contractor.
    The returned function is self-contained.
    """
    def contract_tensors(tensor1_data, tensor1_shape, tensor2_data, tensor2_shape, axes):
        import numpy as np
        import scipy.sparse as sp
        
        # This function can work independently of the module
        t1 = np.array(tensor1_data).reshape(tensor1_shape)
        t2 = np.array(tensor2_data).reshape(tensor2_shape)
        
        # Apply any preprocessing from the config
        if preprocess_config:
            # ... apply preprocessing ...
            pass
        
        result = np.tensordot(t1, t2, axes)
        return result.tolist()
    
    return contract_tensors

# Dictionary of exportable functions
EXPORTABLE = {
    'conv_mod2': standalone_conv_mod2,
    'fft_multiply': standalone_fft_multiply,
    'create_contractor': create_sparse_contractor
}