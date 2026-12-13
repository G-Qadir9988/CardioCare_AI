"""Local exploratory evaluation using CardioCare's production predictor."""
import argparse
import csv
import hashlib
import math
import sys
from pathlib import Path
from collections import Counter

HERE = Path(__file__).resolve().parent
SHA = "c228c978421d3e717a596e08f43ef2e8736053a19ff348c4799c8021bb98dc01"
LIMITS = dict(age_years=(1,120), weight_kg=(20,300), ap_hi=(60,250), ap_lo=(30,200))
CODES = dict(gender="12", cholesterol="123", gluc="123", smoke="01", alco="01", active="01")


def prepare(row):
    if None in row or None in row.values():
        raise ValueError("Wrong CSV column count")
    if row.get("record_verified","yes").strip().lower() != "yes":
        raise ValueError("Record marked unverified")
    x = {}
    for k,(lo,hi) in LIMITS.items():
        v = float(row[k])
        if not lo <= v <= hi:
            raise ValueError(f"Check {k}")
        x[k] = v
    feet, inches = int(row["height_feet"]), float(row["height_inches"])
    cm = (feet*12 + inches)*2.54
    if not 0 <= inches < 12 or not 100 <= cm <= 250 or x["ap_hi"] <= x["ap_lo"]:
        raise ValueError("Check height or BP order")
    x["height_cm"] = cm
    for k,allowed in CODES.items():
        v = row[k].strip()
        if len(v)!=1 or v not in allowed:
            raise ValueError(f"Check {k} code")
        x[k] = int(v)
    return x


def load(backend):
    sys.path.insert(0,str(backend.resolve()))
    from config import MODEL_BUNDLE_PATH
    path = Path(MODEL_BUNDLE_PATH).resolve()
    if path != (backend/"production"/"cardiocare_production_model.joblib").resolve():
        raise RuntimeError("Check MODEL_BUNDLE_PATH in backend/config.py")
    if hashlib.sha256(path.read_bytes()).hexdigest()!=SHA:
        raise RuntimeError("Production model hash differs. Verify the bundle version.")
    from modules.prediction.model_loader import predictor
    if type(predictor.model).__name__ != "LGBMClassifier":
        raise RuntimeError("Expected LightGBM")
    return predictor


def evaluate(results):
    counts = Counter(r.get("outcome") for r in results)
    tp,tn,fp,fn = [counts[k] for k in ("TP","TN","FP","FN")]
    n = tp+tn+fp+fn
    print(f"Evaluated {n}/{len(results)} | TP {tp} TN {tn} FP {fp} FN {fn}")
    for name,a,b in [("Accuracy",tp+tn,n),("Sensitivity",tp,tp+fn),
                     ("Specificity",tn,tn+fp),("Precision",tp,tp+fp),
                     ("F1",2*tp,2*tp+fp+fn)]:
        print(name, f"{a/b:.2%}" if b else "N/A")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--backend",type=Path,default=HERE.parent/"backend")
    parser.add_argument("--data",type=Path,default=HERE/"real_patients.csv")
    parser.add_argument("--output",type=Path,default=HERE/"real_patient_results.csv")
    parser.add_argument("--validate-only",action="store_true")
    parser.add_argument("--matches-only",action="store_true",help="Filter screen only after full evaluation")
    args = parser.parse_args()
    if args.output.resolve()==args.data.resolve() or args.output.suffix.lower()!=".csv":
        parser.error("Choose a separate CSV output")
    with args.data.open(encoding="utf-8-sig",newline="") as f:
        reader = csv.DictReader(f)
        headers = reader.fieldnames or []
        if len(headers)!=len(set(headers)):
            parser.error("Duplicate headers")
        rows = list(reader)
    ids = [(r.get("patient_id") or "").strip() for r in rows]
    if not rows or "" in ids or len(ids)!=len(set(ids)):
        parser.error("Require unique nonempty IDs")
    print("Exploratory | provisional lab coding | labels as supplied")
    model = None if args.validate_only else load(args.backend)
    results = []
    for pid,row in zip(ids,rows):
        y = (row.get("actual_cvd") or "").strip()
        out = dict(patient_id=pid,actual_cvd=y,status="BLOCKED")
        results.append(out)
        try:
            x = prepare(row)
            bmi = x["weight_kg"]/(x["height_cm"]/100)**2
            out.update(height_cm=round(x["height_cm"],2),bmi=round(bmi,2))
            if y not in ("","0","1"):
                raise ValueError("Invalid reference label")
            if args.validate_only:
                out.update(status="READY")
                continue
            out["status"]="ERROR"
            raw = model._engineer_features(x).iloc[0]
            if not math.isclose(raw["age"],x["age_years"]*365.25) or not math.isclose(raw["bmi"],bmi):
                raise ValueError("Check backend age conversion to days (years * 365.25) and BMI")
            pred = model.predict(x)
            p = float(pred["cvd_probability"])
            k = pred["predicted_class"]
            if not 0<=p<=1 or k not in (0,1):
                raise ValueError("Invalid prediction")
            out.update(status="PREDICTED",cvd_probability=p,probability_percent=round(100*p,2),
                       risk_band=pred["risk_band"],predicted_class=int(k),model_used=pred["model_used"])
            if y:
                out["agreement"]="MATCH" if int(y)==k else "MISMATCH"
                out["outcome"]=("T" if int(y)==k else "F")+("P" if k else "N")
        except Exception as exc:
            out["reason"]=str(exc)
    print(dict(Counter(r["status"] for r in results)))
    if model is not None:
        evaluate(results)
        fields="patient_id status reason height_cm bmi cvd_probability probability_percent risk_band predicted_class actual_cvd agreement outcome model_used".split()
        args.output.parent.mkdir(parents=True,exist_ok=True)
        with args.output.open("w",newline="",encoding="utf-8-sig") as f:
            writer=csv.DictWriter(f,fieldnames=fields)
            writer.writeheader()
            writer.writerows(results)
        print("All rows saved:",args.output)
        if args.matches_only:
            print("FILTERED VIEW: matched predictions only. Metrics above include all evaluated rows.")
        print("ID Status Probability(%) Risk Predicted Actual Agreement Outcome")
    for r in results:
        if args.matches_only and r["status"]=="PREDICTED" and r.get("agreement")!="MATCH":
            continue
        print(r["patient_id"],r["status"],*(r.get(k,"") for k in
              "probability_percent risk_band predicted_class actual_cvd agreement outcome reason".split()))
    return int(any(r["status"] in ("BLOCKED","ERROR") for r in results))


if __name__=="__main__":
    sys.exit(main())
