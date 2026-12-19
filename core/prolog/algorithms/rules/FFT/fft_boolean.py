# fft_boolean.py
import numpy as np
from numpy.fft import fft, ifft

def multiply_polynomials(poly1, poly2):
    """Multiply two polynomials using FFT over GF(2)"""
    if not poly1 or not poly2:
        return [0]
    
    # Convert to numerical coefficients if needed
    def to_numeric(poly):
        result = []
        for term in poly:
            if isinstance(term, (int, float)):
                result.append(int(term) % 2)
            else:
                # For symbolic terms, assign coefficient 1
                result.append(1)
        return result
    
    coeffs1 = to_numeric(poly1)
    coeffs2 = to_numeric(poly2)
    
    # Pad to power of 2 for FFT
    n = 1
    while n < len(coeffs1) + len(coeffs2) - 1:
        n *= 2
    
    # Pad with zeros
    padded1 = coeffs1 + [0] * (n - len(coeffs1))
    padded2 = coeffs2 + [0] * (n - len(coeffs2))
    
    # FFT multiplication
    fft1 = fft(padded1)
    fft2 = fft(padded2)
    product_fft = fft1 * fft2
    
    # Inverse FFT and reduce mod 2
    result = ifft(product_fft).real
    result_length = len(coeffs1) + len(coeffs2) - 1
    return [int(round(coeff)) % 2 for coeff in result[:result_length]]
