# Mathematical Analysis: Greedy vs FFT Boolean Expansion

## The Fundamental Trade-off

Given factors `F₁, F₂, ..., Fₙ` where `|Fᵢ|` is the number of OR terms in factor i:

### 1. Greedy Strategy (Multiply Smallest First)
```
Order factors by size: |F₁| ≤ |F₂| ≤ ... ≤ |Fₙ|

Operations:
- Step 1: R₁ = F₁ × F₂ → |R₁| ≤ |F₁| × |F₂| (with absorption)
- Step 2: R₂ = R₁ × F₃ → |R₂| ≤ |R₁| × |F₃|
- ...
- Total multiplications: n-1
```

**Advantages:**
- Early absorption keeps intermediate sizes small
- Each multiplication has at least one small operand
- Memory efficient

**Complexity:** O(n × S × T) where S is average size after absorption, T is largest factor

### 2. FFT-Style Strategy (Divide and Conquer)
```
Recursively divide factors in half:
      F₁...Fₙ
      /      \
  F₁...Fₙ/₂  Fₙ/₂₊₁...Fₙ
    /    \      /    \
   ...  ...   ...   ...

Operations:
- log₂(n) levels
- Each level has n/2ᵏ multiplications of size 2ᵏ
```

**Advantages:**
- Only log₂(n) multiplication levels
- Can use Reed-Muller transform for large operands
- Parallelizable

**Complexity:** O(n × log(n) × M) where M is the maximum intermediate size

### 3. The Crossover Point

The FFT approach becomes better when:
```
n × S × T > n × log(n) × M
```

Simplifying:
```
S × T > log(n) × M
```

Where:
- S = average size with greedy absorption
- T = largest factor size
- M = maximum intermediate size in FFT
- n = number of factors

### 4. Reed-Muller Transform

For Boolean functions, the Reed-Muller transform enables FFT-style multiplication:

```
Boolean function f(x₁, ..., xₙ) can be represented as:
f = ⊕ᵢ aᵢ × ∏ⱼ xⱼ^(bᵢⱼ)

Where ⊕ is XOR and bᵢⱼ ∈ {0,1}
```

**Transform properties:**
- Multiplication becomes convolution
- Complexity: O(n × 2ⁿ) for n variables
- Only efficient for specific structures

### 5. Practical Implications

#### Use Greedy When:
- Many small factors (|Fᵢ| < 4)
- High absorption potential (many complementary literals)
- Memory is constrained
- Factors have different sizes

#### Use FFT-Style When:
- All factors are large (|Fᵢ| ≥ 8)
- Uniform factor sizes
- Parallelization available
- Final size is acceptable without absorption

### 6. The Hybrid Approach

```python
def hybrid_expand(factors):
    # Partition factors
    small = [f for f in factors if size(f) < THRESHOLD]
    large = [f for f in factors if size(f) >= THRESHOLD]
    
    # Process small factors greedily
    if small:
        small_result = greedy_multiply(small)
        
    # Process large factors with FFT
    if large:
        large_result = fft_multiply(large)
        
    # Final combination
    return multiply_with_absorption(small_result, large_result)
```

### 7. Threshold Determination

Empirically, the crossover point is approximately:
```
THRESHOLD ≈ 2^(n/4)
```

Where n is the number of factors.

For example:
- 4 factors: threshold ≈ 2 terms
- 8 factors: threshold ≈ 4 terms  
- 16 factors: threshold ≈ 16 terms

### 8. Real-World Example

Consider: `(a₁ v ... v aₖ) & (b₁ v ... v bₖ) & ... & (z₁ v ... v zₖ)`

- **Greedy**: O(n × k²) with absorption reducing k
- **FFT**: O(k^n) initially, then O(n × log(n) × k^n) operations
- **Hybrid**: Process in chunks of size optimized for available memory

The key insight is that Boolean absorption creates a fundamentally different optimization landscape than polynomial multiplication, making the "best" algorithm highly dependent on the specific expression structure.

Example: (a v b) & (c v ~a) & (d v e)

GREEDY:
Step 1: (a v b) & (c v ~a) = ac v a~a v bc v b~a
                            = ac v false v bc v b~a
                            = ac v bc v b~a
        [size 2] × [size 2] = [size 3] (reduced from 4!)

Step 2: (ac v bc v b~a) & (d v e) = acd v ace v bcd v bce v b~ad v b~ae
        [size 3] × [size 2] = [size 6]

FFT-STYLE:
Would compute: (a v b) & (c v ~a) & (d v e) directly
Missing the early absorption opportunity!

===============================================
CROSSOVER ANALYSIS:
===============================================

Factor sizes: [2, 2, 2, 2, 2, 2, 2, 2] (8 factors)

Greedy cost: 2×2 + 4×2 + 8×2 + 16×2 + 32×2 + 64×2 + 128×2 = 508
FFT cost: 4×(2×2) + 2×(4×4) + 1×(16×16) = 16 + 32 + 256 = 304

FFT wins for uniform sizes!

Factor sizes: [2, 2, 2, 10, 10, 10] (mixed)

Greedy (smart order): 2×2 + 4×2 + 8×10 + 80×10 + 800×10 = 8,888
FFT: Would create 8×1000 intermediate = 8,000

Close, but depends on absorption!

===============================================
KEY INSIGHT:
===============================================

The "best" strategy depends on:
1. Uniformity of factor sizes
2. Absorption opportunities
3. Memory constraints
4. Parallelization capability

Hybrid approach: Use greedy for factors with high absorption potential,
                FFT for large uniform factors