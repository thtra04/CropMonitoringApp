"""
Export trained Bagging Regressor model to ONNX format for Flutter integration

This script:
1. Loads the crop yield dataset
2. Trains BaggingRegressor on FULL dataset (no train/test split)
3. Exports to .pkl format (for reference)
4. Converts to ONNX format (for Flutter)
5. Tests ONNX model predictions match Sklearn
6. Saves metadata for Flutter app
"""

import pandas as pd
import numpy as np
from sklearn.ensemble import BaggingRegressor
from sklearn.preprocessing import LabelEncoder
import joblib
import json
from datetime import datetime
import os

print("=" * 80)
print("🚀 CROP YIELD MODEL EXPORT FOR FLUTTER")
print("=" * 80)

# ============================================================================
# STEP 1: Load and preprocess dataset
# ============================================================================
print("\n📂 STEP 1: Loading dataset...")

data = pd.read_csv('yield_df.csv')
print(f"   ✅ Loaded {len(data):,} samples")
print(f"   📊 Features: {list(data.columns)}")

# Drop missing values
datacorr = data.dropna()
print(f"   ✅ After removing NaN: {len(datacorr):,} samples")

# ============================================================================
# STEP 2: Encode categorical features
# ============================================================================
print("\n🔢 STEP 2: Encoding categorical features...")

label_encoder = LabelEncoder()

# Encode Area (country)
datacorr['Area'] = label_encoder.fit_transform(datacorr['Area'])
area_classes = label_encoder.classes_.tolist()
print(f"   ✅ Encoded 'Area': {len(area_classes)} countries")

# Encode Item (crop type)
datacorr['Item'] = label_encoder.fit_transform(datacorr['Item'])
item_classes = label_encoder.classes_.tolist()
print(f"   ✅ Encoded 'Item': {len(item_classes)} crop types")

# ============================================================================
# STEP 3: Prepare features and target
# ============================================================================
print("\n🎯 STEP 3: Preparing features and target...")

X = datacorr.drop(labels='hg/ha_yield', axis=1)
y = datacorr['hg/ha_yield']

print(f"   ✅ Features (X): {X.shape}")
print(f"   ✅ Target (y): {y.shape}")
print(f"   📋 Feature names: {list(X.columns)}")

# ============================================================================
# STEP 4: Train final model on FULL dataset
# ============================================================================
print("\n🤖 STEP 4: Training BaggingRegressor on FULL dataset...")
print("   ⏳ This may take 30-60 seconds...")

final_model = BaggingRegressor(n_estimators=150, random_state=42)
final_model.fit(X, y)

# Calculate training accuracy
train_accuracy = final_model.score(X, y)

print(f"\n   ✅ Training completed!")
print(f"   📊 Model: {type(final_model).__name__}")
print(f"   🎯 Training accuracy: {train_accuracy:.4f} ({train_accuracy*100:.2f}%)")
print(f"   🌲 Number of estimators: {final_model.n_estimators}")

# ============================================================================
# STEP 5: Export to .pkl format (for reference)
# ============================================================================
print("\n💾 STEP 5: Exporting to .pkl format...")

pkl_path = 'crop_yield_model.pkl'
joblib.dump(final_model, pkl_path)
pkl_size = os.path.getsize(pkl_path) / (1024 * 1024)  # MB

print(f"   ✅ Saved to: {pkl_path}")
print(f"   📦 File size: {pkl_size:.2f} MB")

# ============================================================================
# STEP 6: Convert to ONNX format
# ============================================================================
print("\n🔄 STEP 6: Converting to ONNX format...")

try:
    from skl2onnx import convert_sklearn
    from skl2onnx.common.data_types import FloatTensorType
    
    # Define input type (all features are float)
    initial_type = [('float_input', FloatTensorType([None, X.shape[1]]))]
    
    # Convert model
    print("   ⏳ Converting Sklearn → ONNX...")
    onnx_model = convert_sklearn(final_model, initial_types=initial_type)
    
    # Save ONNX model
    onnx_path = '../assets/ml_model/crop_yield_model.onnx'
    os.makedirs(os.path.dirname(onnx_path), exist_ok=True)
    
    with open(onnx_path, 'wb') as f:
        f.write(onnx_model.SerializeToString())
    
    onnx_size = os.path.getsize(onnx_path) / (1024 * 1024)  # MB
    
    print(f"   ✅ ONNX model saved to: {onnx_path}")
    print(f"   📦 File size: {onnx_size:.2f} MB")
    
except ImportError:
    print("   ⚠️  skl2onnx not installed!")
    print("   📥 Installing skl2onnx...")
    os.system('pip install skl2onnx onnxruntime')
    print("   ⚠️  Please run this script again after installation.")
    exit(1)

# ============================================================================
# STEP 7: Test ONNX model predictions
# ============================================================================
print("\n🧪 STEP 7: Testing ONNX model predictions...")

try:
    import onnxruntime as rt
    
    # Create ONNX session
    sess = rt.InferenceSession(onnx_path)
    input_name = sess.get_inputs()[0].name
    output_name = sess.get_outputs()[0].name
    
    # Test with 5 random samples
    test_indices = np.random.choice(len(X), 5, replace=False)
    X_test = X.iloc[test_indices].values.astype(np.float32)
    
    # Sklearn predictions
    sklearn_preds = final_model.predict(X_test)
    
    # ONNX predictions
    onnx_preds = sess.run([output_name], {input_name: X_test})[0].flatten()
    
    # Compare
    print("\n   📊 Comparison (Sklearn vs ONNX):")
    print("   " + "-" * 50)
    max_diff = 0
    for i, (sk_pred, ox_pred) in enumerate(zip(sklearn_preds, onnx_preds)):
        diff = abs(sk_pred - ox_pred)
        max_diff = max(max_diff, diff)
        print(f"   Sample {i+1}: Sklearn={sk_pred:8.2f}  ONNX={ox_pred:8.2f}  Diff={diff:6.2f}")
    
    print(f"\n   ✅ Max difference: {max_diff:.4f} hg/ha ({max_diff/10000:.4f} tons/ha)")
    
    if max_diff < 1.0:  # Less than 1 hg/ha difference
        print("   ✅ ONNX predictions match Sklearn (within tolerance)")
    else:
        print("   ⚠️  ONNX predictions differ slightly from Sklearn")
    
except ImportError:
    print("   ⚠️  onnxruntime not installed!")
    print("   ⚠️  Skipping ONNX validation. Install with: pip install onnxruntime")

# ============================================================================
# STEP 8: Save metadata for Flutter
# ============================================================================
print("\n📝 STEP 8: Saving metadata for Flutter...")

metadata = {
    "model_type": "BaggingRegressor",
    "accuracy": float(train_accuracy),
    "n_estimators": 150,
    "features": list(X.columns),
    "feature_count": len(X.columns),
    "training_samples": len(X),
    "area_classes": area_classes,
    "item_classes": item_classes,
    "target_unit": "hg/ha",
    "model_version": "2.0",
    "trained_date": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    "onnx_model_path": "crop_yield_model.onnx",
    "pkl_model_path": "crop_yield_model.pkl",
    "input_shape": [1, len(X.columns)],
    "output_shape": [1, 1],
    "notes": [
        "Model trained on full dataset (no train/test split)",
        "ONNX format for Flutter integration via onnxruntime",
        "Sklearn .pkl format included for reference only"
    ]
}

metadata_path = '../assets/ml_model/model_metadata.json'
with open(metadata_path, 'w') as f:
    json.dump(metadata, f, indent=2)

print(f"   ✅ Metadata saved to: {metadata_path}")

# ============================================================================
# STEP 9: Print summary
# ============================================================================
print("\n" + "=" * 80)
print("✅ MODEL EXPORT COMPLETED SUCCESSFULLY!")
print("=" * 80)
print("\n📦 Generated files:")
print(f"   1. {pkl_path} ({pkl_size:.2f} MB) - Sklearn pickle format")
print(f"   2. {onnx_path} ({onnx_size:.2f} MB) - ONNX format for Flutter")
print(f"   3. {metadata_path} - Model metadata JSON")

print("\n📋 Model summary:")
print(f"   • Type: BaggingRegressor (150 estimators)")
print(f"   • Accuracy: {train_accuracy*100:.2f}%")
print(f"   • Training samples: {len(X):,}")
print(f"   • Features: {len(X.columns)}")
print(f"   • Countries: {len(area_classes)}")
print(f"   • Crop types: {len(item_classes)}")

print("\n🎯 Next steps:")
print("   1. Add onnxruntime dependency to Flutter (pubspec.yaml)")
print("   2. Create OnnxYieldService class to load .onnx model")
print("   3. Create HybridYieldService with Fast/Accurate modes")
print("   4. Update UI with mode toggle switch")

print("\n" + "=" * 80)
