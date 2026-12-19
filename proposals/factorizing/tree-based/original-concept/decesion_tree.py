def embedding_to_decision_tree(embeddings, labels, max_depth=10):
    """Transform word embeddings to decision tree representation"""
    
    def find_best_split(X, y, feature_mask):
        best_gain = 0
        best_feature = None
        best_threshold = None
        
        # Try splitting on each available dimension
        for feature in range(X.shape[1]):
            if feature_mask[feature]:
                continue
                
            # Find optimal threshold for this feature
            thresholds = np.unique(X[:, feature])
            for threshold in thresholds:
                # Calculate information gain
                left_mask = X[:, feature] <= threshold
                right_mask = ~left_mask
                
                if left_mask.sum() == 0 or right_mask.sum() == 0:
                    continue
                    
                gain = calculate_information_gain(y, y[left_mask], y[right_mask])
                
                if gain > best_gain:
                    best_gain = gain
                    best_feature = feature
                    best_threshold = threshold
        
        return best_feature, best_threshold, best_gain
    
    # Recursive tree building function
    def build_tree(X, y, depth=0, feature_mask=None):
        if feature_mask is None:
            feature_mask = np.zeros(X.shape[1], dtype=bool)
            
        if depth >= max_depth or np.unique(y).size == 1:
            return {"type": "leaf", "value": most_common(y)}
            
        feature, threshold, gain = find_best_split(X, y, feature_mask)
        
        if feature is None or gain == 0:
            return {"type": "leaf", "value": most_common(y)}
            
        # Create masks for left and right branches
        left_mask = X[:, feature] <= threshold
        right_mask = ~left_mask
        
        # Create new feature mask for this branch
        new_mask = feature_mask.copy()
        new_mask[feature] = True
        
        # Build subtrees
        left_tree = build_tree(X[left_mask], y[left_mask], depth+1, new_mask)
        right_tree = build_tree(X[right_mask], y[right_mask], depth+1, new_mask)
        
        return {
            "type": "node",
            "feature": feature,
            "threshold": threshold,
            "left": left_tree,
            "right": right_tree
        }
    
    return build_tree(embeddings, labels)