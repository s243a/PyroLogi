#!/usr/bin/env python3
"""
SVD-Based Boolean Expression Factorization

This module implements Boolean expression factorization using SVD
to discover optimal factorization patterns based on term-variable
relationships.
"""

import numpy as np
from scipy import linalg
import re
import matplotlib.pyplot as plt

class BooleanExpression:
    """Represents and manipulates Boolean expressions"""
    
    def __init__(self, expression=None):
        """Initialize with an expression string or term list"""
        self.raw_expression = expression
        self.variables = set()
        self.terms = []
        self.var_to_idx = {}
        self.idx_to_var = {}
        
        if expression:
            self.parse_expression(expression)
    
    def parse_expression(self, expression):
        """Parse a Boolean expression in SOP form"""
        # Handle expressions like "(a AND b) OR (a AND c)"
        # This is a simplified parser - real implementation would be more robust
        
        # Convert to a standardized format
        expr = expression.lower()
        expr = expr.replace('(', '').replace(')', '')
        expr = expr.replace('∧', ' and ').replace('∨', ' or ')
        
        # Split into terms
        terms = expr.split(' or ')
        
        for term in terms:
            # Process each term (AND of literals)
            literals = term.split(' and ')
            term_vars = {}
            
            for lit in literals:
                lit = lit.strip()
                negated = False
                
                # Handle negated variables (NOT x or ~x or !x)
                if lit.startswith('not ') or lit.startswith('~') or lit.startswith('!'):
                    negated = True
                    if lit.startswith('not '):
                        var_name = lit[4:].strip()
                    else:
                        var_name = lit[1:].strip()
                else:
                    var_name = lit
                
                # Store variable with its polarity
                self.variables.add(var_name)
                term_vars[var_name] = not negated  # True for positive, False for negated
            
            self.terms.append(term_vars)
        
        # Create mappings between variable names and indices
        self.var_to_idx = {var: idx for idx, var in enumerate(sorted(self.variables))}
        self.idx_to_var = {idx: var for var, idx in self.var_to_idx.items()}
    
    def create_variable_matrix(self):
        """Create a term-variable matrix for SVD analysis"""
        n_terms = len(self.terms)
        n_vars = len(self.variables)
        
        # Initialize matrix
        matrix = np.zeros((n_terms, n_vars))
        
        # Fill the matrix
        for i, term in enumerate(self.terms):
            for var, is_positive in term.items():
                j = self.var_to_idx[var]
                # 1 for positive, -1 for negated, 0 for absent
                matrix[i, j] = 1 if is_positive else -1
        
        return matrix
    
    def svd_analysis(self, k=None):
        """Perform SVD on the term-variable matrix"""
        # Create the matrix
        matrix = self.create_variable_matrix()
        
        # Apply SVD
        U, s, Vh = linalg.svd(matrix, full_matrices=False)
        
        # Truncate to top-k components if specified
        if k is not None and k < len(s):
            U = U[:, :k]
            s = s[:k]
            Vh = Vh[:k, :]
        
        return U, s, Vh, matrix
    
    def identify_variable_clusters(self, threshold=0.5):
        """Identify variable clusters for factorization using SVD"""
        # Perform SVD analysis
        U, s, Vh, matrix = self.svd_analysis()
        
        # Variable embeddings are in Vh rows
        variable_embeddings = Vh
        
        # Normalize embeddings for better clustering
        norms = np.sqrt((variable_embeddings ** 2).sum(axis=1))
        norm_embeddings = variable_embeddings / norms[:, np.newaxis]
        
        # Calculate similarity matrix between variables
        similarity = np.abs(norm_embeddings @ norm_embeddings.T)
        
        # Find clusters using similarity threshold
        clusters = []
        used_vars = set()
        
        # Start clustering from most important singular vectors
        for i in range(len(self.variables)):
            if i in used_vars:
                continue
                
            cluster = {i}
            used_vars.add(i)
            
            # Find similar variables
            for j in range(len(self.variables)):
                if j not in used_vars and similarity[i, j] > threshold:
                    cluster.add(j)
                    used_vars.add(j)
            
            if cluster:
                clusters.append(cluster)
        
        # Convert indices back to variable names
        var_clusters = []
        for cluster in clusters:
            var_cluster = [self.idx_to_var[idx] for idx in cluster]
            var_clusters.append(var_cluster)
        
        return var_clusters, norm_embeddings, similarity
    
    def suggest_factorization(self):
        """Suggest factorization based on SVD analysis"""
        var_clusters, embeddings, similarity = self.identify_variable_clusters()
        
        print("SVD Analysis Results:")
        print("---------------------")
        print(f"Expression: {self.raw_expression}")
        print(f"Identified {len(var_clusters)} variable clusters:")
        
        for i, cluster in enumerate(var_clusters):
            print(f"Cluster {i+1}: {', '.join(cluster)}")
        
        # Analyze variable co-occurrence
        matrix = self.create_variable_matrix()
        co_occurrence = (matrix.T @ matrix) > 0
        
        print("\nSuggested Factorization Strategy:")
        
        # Identify global variables (appear in most terms)
        term_coverage = np.abs(matrix).sum(axis=0) / len(self.terms)
        global_vars = [self.idx_to_var[i] for i, cov in enumerate(term_coverage) if cov > 0.7]
        
        if global_vars:
            print(f"Global factors: {', '.join(global_vars)}")
        
        # Identify mutually exclusive variable groups
        exclusive_pairs = []
        for i in range(len(self.variables)):
            for j in range(i+1, len(self.variables)):
                if co_occurrence[i, j] == 0 and term_coverage[i] > 0.3 and term_coverage[j] > 0.3:
                    exclusive_pairs.append((self.idx_to_var[i], self.idx_to_var[j]))
        
        if exclusive_pairs:
            print("Mutually exclusive variables (OR factorization candidates):")
            for var1, var2 in exclusive_pairs:
                print(f"  {var1} OR {var2}")
        
        # Return key information for factorization
        return {
            'global_vars': global_vars,
            'var_clusters': var_clusters,
            'exclusive_pairs': exclusive_pairs,
            'embeddings': embeddings
        }
    
    def visualize_variable_relationships(self):
        """Visualize variable relationships based on SVD analysis"""
        # Perform SVD and get variable embeddings
        U, s, Vh, matrix = self.svd_analysis(k=2)  # Project to 2D for visualization
        
        # Variable embeddings are in Vh rows
        embeddings = Vh
        
        # Set up the plot
        plt.figure(figsize=(10, 8))
        
        # Plot the variables in the 2D embedding space
        for i, var in self.idx_to_var.items():
            x, y = embeddings[0, i], embeddings[1, i]
            plt.scatter(x, y, s=100)
            plt.text(x + 0.02, y + 0.02, var, fontsize=12)
        
        # Calculate and plot the term positions
        term_positions = matrix @ embeddings.T
        for i, term in enumerate(self.terms):
            term_name = ' ∧ '.join([('¬' + v if not pos else v) for v, pos in term.items()])
            x, y = term_positions[i, 0], term_positions[i, 1]
            plt.scatter(x, y, marker='x', color='red')
            plt.text(x + 0.02, y + 0.02, f"Term {i+1}: {term_name}", fontsize=10, color='red')
        
        plt.axhline(y=0, color='k', linestyle='-', alpha=0.3)
        plt.axvline(x=0, color='k', linestyle='-', alpha=0.3)
        plt.grid(alpha=0.3)
        plt.title('Variable and Term Relationships in SVD Space')
        plt.xlabel('First Singular Vector')
        plt.ylabel('Second Singular Vector')
        
        # Return the figure for display or saving
        return plt.gcf()


def factorize_expression(expr_str):
    """Factorize a Boolean expression using SVD analysis"""
    expr = BooleanExpression(expr_str)
    return expr.suggest_factorization()


# Example usage
if __name__ == "__main__":
    # Example expressions to analyze
    examples = [
        "(a AND b) OR (a AND c)",  # Simple common factor
        "(a AND b) OR (a AND NOT b)",  # Simplifies to just 'a'
        "(a AND b AND c) OR (a AND b AND NOT c)",  # Common factor a AND b
        "(a AND b) OR (a AND c) OR (d AND b) OR (d AND c)",  # (a OR d) AND (b OR c)
        "(a AND b AND c) OR (a AND b AND d) OR (a AND e AND c) OR (a AND e AND d)"  # Complex factorization
    ]
    
    for i, example in enumerate(examples):
        print(f"\n\nExample {i+1}: {example}")
        print("=" * 50)
        
        expr = BooleanExpression(example)
        expr.suggest_factorization()
        
        # Visualize the variable relationships
        fig = expr.visualize_variable_relationships()
        plt.savefig(f"example_{i+1}_svd_analysis.png")
        plt.close()
        
        print("\n")