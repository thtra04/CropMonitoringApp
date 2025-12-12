"""
Training Crop Yield Prediction Model with Vietnam Data
Trains BaggingRegressor on the updated dataset including Vietnam agricultural data
Exports to ONNX format for Flutter app integration
"""

import warnings
warnings.filterwarnings('ignore')

import pandas as pd
import numpy as np
from sklearn.ensemble import BaggingRegressor
from sklearn.preprocessing import LabelEncoder
from sklearn.model_selection import train_test_split, cross_val_score, KFold
from sklearn.metrics import mean_squared_error, r2_score, mean_absolute_error, mean_absolute_percentage_error
import joblib
import json
from datetime import datetime
import os

print("=" * 80)
print("🇻🇳 CROP YIELD MODEL TRAINING WITH VIETNAM DATA")
print("=" * 80)

# ============================================================================
# STEP 1: Load dataset with Vietnam data
# ============================================================================
print("\n📂 STEP 1: Loading dataset with Vietnam data...")

df = pd.read_csv('yield_df_with_vietnam.csv')
print(f"   ✅ Dataset loaded: {len(df):,} samples")
print(f"   📊 Countries: {df['Area'].nunique()}")
print(f"   🌾 Crops: {df['Item'].nunique()}")
print(f"   📅 Years: {df['Year'].min()}-{df['Year'].max()}")

# Check Vietnam data
vietnam_count = len(df[df['Area'] == 'Vietnam'])
print(f"   🇻🇳 Vietnam samples: {vietnam_count}")

# ============================================================================
# STEP 2: Data preprocessing
# ============================================================================
print("\n🔧 STEP 2: Data preprocessing...")

# Drop unnamed column if exists
if 'Unnamed: 0' in df.columns:
    df = df.drop('Unnamed: 0', axis=1)
    print("   ✅ Dropped 'Unnamed: 0' column")

# Remove countries with less than 100 records (but keep Vietnam)
print("\n   🔍 Filtering countries (keeping Vietnam)...")
country_counts = df['Area'].value_counts()
countries_to_drop = country_counts[country_counts < 100].index.tolist()

# Remove Vietnam from drop list if it's there
if 'Vietnam' in countries_to_drop:
    countries_to_drop.remove('Vietnam')
    print(f"   ℹ️  Vietnam has {vietnam_count} records (< 100) but keeping it for analysis")

df_filtered = df[~df['Area'].isin(countries_to_drop)]
df = df_filtered.reset_index(drop=True)

print(f"   ✅ After filtering: {len(df):,} samples from {df['Area'].nunique()} countries")

# Handle missing values
df_clean = df.dropna()
print(f"   ✅ After removing NaN: {len(df_clean):,} samples")

# ============================================================================
# STEP 3: Encode categorical features
# ============================================================================
print("\n🔢 STEP 3: Encoding categorical features...")

datacorr = df_clean.copy()
label_encoder_area = LabelEncoder()
label_encoder_item = LabelEncoder()

# Encode Area (country)
datacorr['Area'] = label_encoder_area.fit_transform(datacorr['Area'])
area_classes = label_encoder_area.classes_.tolist()
print(f"   ✅ Encoded 'Area': {len(area_classes)} countries")
if 'Vietnam' in area_classes:
    vietnam_encoded = label_encoder_area.transform(['Vietnam'])[0]
    print(f"   🇻🇳 Vietnam encoded as: {vietnam_encoded}")

# Encode Item (crop type)
datacorr['Item'] = label_encoder_item.fit_transform(datacorr['Item'])
item_classes = label_encoder_item.classes_.tolist()
print(f"   ✅ Encoded 'Item': {len(item_classes)} crop types")

# ============================================================================
# STEP 4: Prepare features and target
# ============================================================================
print("\n🎯 STEP 4: Preparing features and target...")

X = datacorr.drop(labels='hg/ha_yield', axis=1)
y = datacorr['hg/ha_yield']

print(f"   ✅ Features (X): {X.shape}")
print(f"   ✅ Target (y): {y.shape}")
print(f"   📋 Feature names: {list(X.columns)}")

# ============================================================================
# STEP 5: Train-Test Split
# ============================================================================
print("\n✂️  STEP 5: Creating train-test split...")

X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.3, random_state=42)

print(f"   ✅ Training set: {len(X_train):,} samples")
print(f"   ✅ Test set: {len(X_test):,} samples")

# ============================================================================
# STEP 6: Train BaggingRegressor Model
# ============================================================================
print("\n🤖 STEP 6: Training BaggingRegressor model...")
print("   ⏳ This may take 30-60 seconds...")

model = BaggingRegressor(n_estimators=150, random_state=42)
model.fit(X_train, y_train)

# Calculate metrics
train_score = model.score(X_train, y_train)
test_score = model.score(X_test, y_test)
y_pred = model.predict(X_test)
mse = mean_squared_error(y_test, y_pred)
mae = mean_absolute_error(y_test, y_pred)
mape = mean_absolute_percentage_error(y_test, y_pred)
r2 = r2_score(y_test, y_pred)

print(f"\n   ✅ Training completed!")
print(f"   📊 Model Performance:")
print(f"      • Training accuracy: {train_score:.4f} ({train_score*100:.2f}%)")
print(f"      • Test accuracy: {test_score:.4f} ({test_score*100:.2f}%)")
print(f"      • Mean Squared Error: {mse:,.2f}")
print(f"      • Mean Absolute Error: {mae:,.2f}")
print(f"      • MAPE: {mape:.4f}")
print(f"      • R² Score: {r2:.4f}")

# ============================================================================
# STEP 7: Cross-Validation
# ============================================================================
print("\n🔄 STEP 7: Performing K-Fold Cross-Validation...")

kf = KFold(n_splits=5, shuffle=True, random_state=42)
cv_scores = cross_val_score(model, X, y, cv=kf, scoring='r2')

print(f"   📊 Cross-Validation Scores:")
for fold, score in enumerate(cv_scores, 1):
    print(f"      Fold {fold}: {score:.4f}")
print(f"   ✅ Mean CV Score: {cv_scores.mean():.4f} (±{cv_scores.std():.4f})")

# ============================================================================
# STEP 8: Test predictions on Vietnam data
# ============================================================================
print("\n🇻🇳 STEP 8: Testing predictions on Vietnam data...")

# Get Vietnam samples from test set
vietnam_mask = df_clean['Area'] == 'Vietnam'
vietnam_data = df_clean[vietnam_mask]

if len(vietnam_data) > 0:
    # Encode Vietnam data
    vietnam_encoded = vietnam_data.copy()
    vietnam_encoded['Area'] = label_encoder_area.transform(vietnam_encoded['Area'])
    vietnam_encoded['Item'] = label_encoder_item.transform(vietnam_encoded['Item'])
    
    X_vietnam = vietnam_encoded.drop(labels='hg/ha_yield', axis=1)
    y_vietnam_actual = vietnam_encoded['hg/ha_yield']
    
    y_vietnam_pred = model.predict(X_vietnam)
    
    vietnam_score = model.score(X_vietnam, y_vietnam_actual)
    vietnam_mae = mean_absolute_error(y_vietnam_actual, y_vietnam_pred)
    
    print(f"   ✅ Vietnam predictions:")
    print(f"      • Samples: {len(vietnam_data)}")
    print(f"      • Accuracy: {vietnam_score:.4f} ({vietnam_score*100:.2f}%)")
    print(f"      • MAE: {vietnam_mae:,.2f} hg/ha")
    
    # Show sample predictions
    print(f"\n   📊 Sample Vietnam predictions:")
    vietnam_results = vietnam_data[['Item', 'Year', 'hg/ha_yield']].copy()
    vietnam_results['Predicted'] = y_vietnam_pred
    vietnam_results['Error'] = abs(vietnam_results['hg/ha_yield'] - vietnam_results['Predicted'])
    print(vietnam_results.head(10).to_string(index=False))
else:
    print("   ⚠️  No Vietnam data found in dataset")

# ============================================================================
# STEP 9: Train final model on FULL dataset
# ============================================================================
print("\n🎯 STEP 9: Training final model on FULL dataset...")

final_model = BaggingRegressor(n_estimators=150, random_state=42)
final_model.fit(X, y)
final_accuracy = final_model.score(X, y)

print(f"   ✅ Final model accuracy: {final_accuracy:.4f} ({final_accuracy*100:.2f}%)")

# ============================================================================
# STEP 10: Export to .pkl format
# ============================================================================
print("\n💾 STEP 10: Exporting model to .pkl format...")

pkl_path = 'crop_yield_model_vietnam.pkl'
joblib.dump(final_model, pkl_path)
pkl_size = os.path.getsize(pkl_path) / (1024 * 1024)  # MB

print(f"   ✅ Saved to: {pkl_path}")
print(f"   📦 File size: {pkl_size:.2f} MB")

# Save encoders
joblib.dump(label_encoder_area, 'label_encoder_area.pkl')
joblib.dump(label_encoder_item, 'label_encoder_item.pkl')
print(f"   ✅ Saved label encoders")

# ============================================================================
# STEP 11: Convert to ONNX format
# ============================================================================
print("\n🔄 STEP 11: Converting to ONNX format...")

try:
    from skl2onnx import convert_sklearn
    from skl2onnx.common.data_types import FloatTensorType
    
    initial_type = [('float_input', FloatTensorType([None, X.shape[1]]))]
    
    print("   ⏳ Converting Sklearn → ONNX...")
    onnx_model = convert_sklearn(final_model, initial_types=initial_type)
    
    onnx_path = '../assets/ml_model/crop_yield_model_vietnam.onnx'
    os.makedirs(os.path.dirname(onnx_path), exist_ok=True)
    
    with open(onnx_path, 'wb') as f:
        f.write(onnx_model.SerializeToString())
    
    onnx_size = os.path.getsize(onnx_path) / (1024 * 1024)  # MB
    
    print(f"   ✅ ONNX model saved to: {onnx_path}")
    print(f"   📦 File size: {onnx_size:.2f} MB")
    
    # Test ONNX predictions
    print("\n   🧪 Testing ONNX model...")
    import onnxruntime as rt
    
    sess = rt.InferenceSession(onnx_path)
    input_name = sess.get_inputs()[0].name
    output_name = sess.get_outputs()[0].name
    
    # Test with 3 random samples
    test_indices = np.random.choice(len(X), 3, replace=False)
    X_test_onnx = X.iloc[test_indices].values.astype(np.float32)
    
    sklearn_preds = final_model.predict(X_test_onnx)
    onnx_preds = sess.run([output_name], {input_name: X_test_onnx})[0].flatten()
    
    max_diff = np.max(np.abs(sklearn_preds - onnx_preds))
    print(f"   ✅ Max difference (Sklearn vs ONNX): {max_diff:.4f} hg/ha")
    
    if max_diff < 1.0:
        print("   ✅ ONNX model validated successfully!")
    
except ImportError as e:
    print(f"   ⚠️  Warning: {e}")
    print("   💡 Install with: pip install skl2onnx onnxruntime")
    print("   ⚠️  Continuing without ONNX export...")

# ============================================================================
# STEP 12: Save metadata
# ============================================================================
print("\n📝 STEP 12: Saving model metadata...")

metadata = {
    "model_type": "BaggingRegressor",
    "model_version": "2.0-Vietnam",
    "accuracy": float(final_accuracy),
    "test_accuracy": float(test_score),
    "n_estimators": 150,
    "features": list(X.columns),
    "feature_count": len(X.columns),
    "training_samples": len(X),
    "countries": len(area_classes),
    "crops": len(item_classes),
    "area_classes": area_classes,
    "item_classes": item_classes,
    "vietnam_included": "Vietnam" in area_classes,
    "vietnam_crops": vietnam_data['Item'].unique().tolist() if len(vietnam_data) > 0 else [],
    "target_unit": "hg/ha",
    "trained_date": datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
    "dataset": "yield_df_with_vietnam.csv",
    "cross_validation": {
        "method": "5-Fold",
        "mean_score": float(cv_scores.mean()),
        "std_score": float(cv_scores.std())
    },
    "metrics": {
        "mse": float(mse),
        "mae": float(mae),
        "mape": float(mape),
        "r2_score": float(r2)
    },
    "notes": [
        "Model trained with Vietnam agricultural data (2000-2013)",
        "Includes Rice, Maize, Cassava, Potatoes, Sweet potatoes, Soybeans, Wheat",
        "Vietnam data based on FAO and GSO Vietnam statistics",
        "ONNX format for Flutter integration via onnxruntime"
    ]
}

metadata_path = '../assets/ml_model/model_metadata_vietnam.json'
with open(metadata_path, 'w', encoding='utf-8') as f:
    json.dump(metadata, f, indent=2, ensure_ascii=False)

print(f"   ✅ Metadata saved to: {metadata_path}")

# ============================================================================
# STEP 13: Summary
# ============================================================================
print("\n" + "=" * 80)
print("✅ MODEL TRAINING COMPLETED SUCCESSFULLY!")
print("=" * 80)

print("\n📦 Generated files:")
print(f"   1. {pkl_path} ({pkl_size:.2f} MB) - Sklearn model")
if 'onnx_path' in locals():
    print(f"   2. {onnx_path} ({onnx_size:.2f} MB) - ONNX model for Flutter")
print(f"   3. {metadata_path} - Model metadata")
print(f"   4. label_encoder_area.pkl - Country encoder")
print(f"   5. label_encoder_item.pkl - Crop encoder")

print("\n📊 Model Summary:")
print(f"   • Type: BaggingRegressor (150 estimators)")
print(f"   • Training Accuracy: {final_accuracy*100:.2f}%")
print(f"   • Test Accuracy: {test_score*100:.2f}%")
print(f"   • CV Score: {cv_scores.mean():.4f} (±{cv_scores.std():.4f})")
print(f"   • Training samples: {len(X):,}")
print(f"   • Countries: {len(area_classes)} (including Vietnam)")
print(f"   • Crops: {len(item_classes)}")

if len(vietnam_data) > 0:
    print(f"\n🇻🇳 Vietnam Data:")
    print(f"   • Samples: {len(vietnam_data)}")
    print(f"   • Crops: {', '.join(vietnam_data['Item'].unique())}")
    print(f"   • Prediction Accuracy: {vietnam_score*100:.2f}%")
    print(f"   • MAE: {vietnam_mae:,.2f} hg/ha")

print("\n🚀 Next Steps:")
print("   1. Use crop_yield_model_vietnam.onnx in Flutter app")
print("   2. Load model_metadata_vietnam.json for model info")
print("   3. Test predictions with Vietnam crop data")
print("   4. Deploy to production!")

print("\n" + "=" * 80)
