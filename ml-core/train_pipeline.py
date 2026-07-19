# ml-core/train_pipeline.py
import pandas as pd
import numpy as np
import joblib
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.linear_model import LogisticRegression
from sklearn.ensemble import RandomForestClassifier
from xgboost import XGBClassifier
from sklearn.metrics import classification_report, roc_auc_score

def execute_training_pipeline(data_path):
    print("[+] Ingesting historical health records...")
    df = pd.read_csv(data_path)
    
    # Preprocessing: Ensure clinical boundaries
    df = df[(df['BMI'] >= 12) & (df['BMI'] <= 90)]
    
    # Split features and target
    X = df.drop(columns=['HeartDiseaseorAttack'])
    y = df['HeartDiseaseorAttack'].astype(int)
    
    # Stratified split to retain imbalanced ratio in both datasets
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.30, random_state=42, stratify=y
    )
    
    # --- 1. Logistic Regression Baseline ---
    print("[+] Training Logistic Regression baseline framework...")
    scaler = StandardScaler()
    X_train_scaled = scaler.fit_transform(X_train)
    X_test_scaled = scaler.transform(X_test)
    
    lr_model = LogisticRegression(class_weight='balanced', max_iter=1000, random_state=42)
    lr_model.fit(X_train_scaled, y_train)
    
    # Evaluate Logistic Regression (Added Full Report and Accuracy)
    y_pred_lr = lr_model.predict(X_test_scaled)
    y_prob_lr = lr_model.predict_proba(X_test_scaled)[:, 1]
    print(f"[*] Baseline Logistic Regression ROC-AUC: {roc_auc_score(y_test, y_prob_lr):.4f}")
    print("\n=== Baseline Logistic Regression Classification Report ===")
    print(classification_report(y_test, y_pred_lr, digits=4))
    print("-" * 60)
    
    # --- 2. Balanced Random Forest ---
    print("[+] Training Ensemble Random Forest Classifier...")
    rf_model = RandomForestClassifier(n_estimators=100, max_depth=10, class_weight='balanced', random_state=42, n_jobs=-1)
    rf_model.fit(X_train, y_train)
    
    # Evaluate Random Forest (Added Full Report and Accuracy)
    y_pred_rf = rf_model.predict(X_test)
    y_prob_rf = rf_model.predict_proba(X_test)[:, 1]
    print(f"[*] Random Forest ROC-AUC: {roc_auc_score(y_test, y_prob_rf):.4f}")
    print("\n=== Ensemble Random Forest Classification Report ===")
    print(classification_report(y_test, y_pred_rf, digits=4))
    print("-" * 60)
    
    # --- 3. XGBoost Classifier ---
    print("[+] Training Production XGBoost Classifier...")
    
    # Imbalance handle karne ke liye scale_pos_weight lagaya hai (68923 / 7166 ≈ 9.6)
    scale_weight = (y_train == 0).sum() / (y_train == 1).sum()
    
    xgb_model = XGBClassifier(
        n_estimators=100, 
        max_depth=6, 
        scale_pos_weight=scale_weight, 
        random_state=42, 
        eval_metric='logloss'
    )
    xgb_model.fit(X_train, y_train)
    
    # Evaluate XGBoost
    y_pred_xgb = xgb_model.predict(X_test)
    y_prob_xgb = xgb_model.predict_proba(X_test)[:, 1]
    print(f"[*] Production XGBoost ROC-AUC: {roc_auc_score(y_test, y_prob_xgb):.4f}")
    print("\n=== Production XGBoost Classification Report ===")
    print(classification_report(y_test, y_pred_xgb, digits=4))
    print("-" * 60)
    
    # Serialize model and scaler artifacts for FastAPI integration
    print("[+] Archiving production components...")
    # Ab hum XGBoost model save kar rahe hain kyunki yeh advanced hai
    joblib.dump(xgb_model, 'cardiocare_xgb_model.pkl') 
    joblib.dump(scaler, 'cardiocare_scaler.pkl')
    print("[+] Success. Training components successfully archived.")

if __name__ == "__main__":
    execute_training_pipeline('CardioCare_HeartDisease_Dataset_BRFSS2015 (1).csv')