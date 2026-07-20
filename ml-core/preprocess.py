# ml-core/preprocess.py
import pandas as pd
from sklearn.model_selection import train_test_split
import os

def clean_and_prepare_data(input_file):
    print("[+] Starting Data Cleaning Process...")
    
    # 1. Load the raw data
    if not os.path.exists(input_file):
        print(f"[-] Error: {input_file} not found!")
        return
    df = pd.read_csv(input_file)
    print(f"[*] Loaded raw dataset shape: {df.shape}")
    
    # 2. Data Cleaning: Filter out clinical BMI outliers
    # BMIs greater than 90 or less than 12 are dropped to avoid distorting tree boundaries
    df_cleaned = df[(df['BMI'] >= 12) & (df['BMI'] <= 90)]
    print(f"[*] Shape after removing extreme BMI outliers: {df_cleaned.shape}")
    
    # 3. Separate features (X) and target label (y)
    X = df_cleaned.drop(columns=['HeartDiseaseorAttack'])
    y = df_cleaned['HeartDiseaseorAttack'].astype(int)
    
    # 4. Preprocessing: Perform a Stratified Split (70% Train, 30% Test)
    # This preserves the exact 90.58% / 9.42% class imbalance ratio across both subsets
    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.30, random_state=42, stratify=y
    )
    
    # 5. Combine features and labels back together for clean saving
    train_data = X_train.copy()
    train_data['HeartDiseaseorAttack'] = y_train
    
    test_data = X_test.copy()
    test_data['HeartDiseaseorAttack'] = y_test
    
    # 6. Save the cleaned, split data back to disk as separate operational tracks
    print("[+] Saving split data subsets into ml-core...")
    train_data.to_csv('train_cleaned.csv', index=False)
    test_data.to_csv('test_cleaned.csv', index=False)
    
    print("[+] Success! 'train_cleaned.csv' and 'test_cleaned.csv' are ready.")

if __name__ == "__main__":
    clean_and_prepare_data('CardioCare_HeartDisease_Dataset_BRFSS2015 (1).csv')