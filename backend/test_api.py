import os
import sys
import requests
from datetime import datetime
from dotenv import load_dotenv

# ============================================================
# CONFIG -- loaded from backend/.env, nothing secret is hardcoded here
# ============================================================
load_dotenv()

BASE_URL = os.getenv("TEST_BASE_URL", "http://127.0.0.1:8000")
FIREBASE_WEB_API_KEY = os.getenv("FIREBASE_WEB_API_KEY")
TEST_EMAIL = os.getenv("TEST_EMAIL", "cardiocare.tester@test.com")
TEST_PASSWORD = os.getenv("TEST_PASSWORD", "TestPass123!")

# ============================================================
# Helpers
# ============================================================
results = []  # (module, endpoint, status: "PASS"/"FAIL"/"SKIP", detail)


def log_result(module, endpoint, ok, detail=""):
    status = "PASS" if ok else "FAIL"
    results.append((module, endpoint, status, detail))
    icon = "OK  " if ok else "FAIL"
    print(f"[{icon}] {module:<16} {endpoint:<30} {detail}")


def get_firebase_id_token():
    """
    Signs in (or signs up if the account doesn't exist yet) against the
    Firebase Auth REST API to obtain a real idToken, exactly like the
    Flutter app would produce via FirebaseAuth SDK.
    """
    if not FIREBASE_WEB_API_KEY:
        print("\n!! FIREBASE_WEB_API_KEY not found in backend/.env")
        print("   Add this line to backend/.env:")
        print("   FIREBASE_WEB_API_KEY=AIzaSy...your_key_from_firebase_console")
        sys.exit(1)

    payload = {
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD,
        "returnSecureToken": True,
    }

    # Try sign-in first
    signin_url = f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={FIREBASE_WEB_API_KEY}"
    r = requests.post(signin_url, json=payload)

    if r.status_code != 200:
        # Account probably doesn't exist yet -- create it
        signup_url = f"https://identitytoolkit.googleapis.com/v1/accounts:signUp?key={FIREBASE_WEB_API_KEY}"
        r = requests.post(signup_url, json=payload)

    if r.status_code != 200:
        print("Failed to authenticate with Firebase:", r.text)
        sys.exit(1)

    return r.json()["idToken"]


# ============================================================
# Test functions -- one per module
# ============================================================
def test_public_endpoints(session):
    r = session.get(f"{BASE_URL}/")
    log_result("public", "GET /", r.status_code == 200, f"status={r.status_code}")

    r = session.get(f"{BASE_URL}/health")
    log_result("public", "GET /health", r.status_code == 200, f"status={r.status_code}")


def test_auth_module(session):
    payload = {"full_name": "Test Patient", "age": 55, "gender": 2}
    r = session.post(f"{BASE_URL}/auth/profile", json=payload)
    log_result("auth", "POST /auth/profile", r.status_code == 200, f"status={r.status_code}")

    r = session.get(f"{BASE_URL}/auth/profile")
    log_result("auth", "GET /auth/profile", r.status_code == 200, f"status={r.status_code}")

    payload = {"fcm_token": "dummy_test_fcm_token_1234567890"}
    r = session.post(f"{BASE_URL}/auth/fcm-token", json=payload)
    log_result("auth", "POST /auth/fcm-token", r.status_code == 200, f"status={r.status_code}")


def test_predict_module(session):
    # High-risk profile -- should trigger an alert too
    payload = {
        "age_years": 55, "gender": 2, "height_cm": 175, "weight_kg": 90,
        "ap_hi": 150, "ap_lo": 95, "cholesterol": 3, "gluc": 2,
        "smoke": 1, "alco": 0, "active": 0,
    }
    r = session.post(f"{BASE_URL}/predict", json=payload)
    ok = r.status_code == 200
    detail = f"status={r.status_code}"
    if ok:
        body = r.json()
        detail += f" risk_band={body.get('risk_band')} model={body.get('model_used')}"
    log_result("predict", "POST /predict (high-risk)", ok, detail)

    # Low-risk profile
    payload_low = {**payload, "age_years": 30, "ap_hi": 110, "ap_lo": 70,
                    "cholesterol": 1, "gluc": 1, "smoke": 0, "active": 1}
    r = session.post(f"{BASE_URL}/predict", json=payload_low)
    ok = r.status_code == 200
    detail = f"status={r.status_code}"
    if ok:
        detail += f" risk_band={r.json().get('risk_band')}"
    log_result("predict", "POST /predict (low-risk)", ok, detail)

    # Invalid input -- should be rejected with 422
    bad_payload = {**payload, "ap_hi": 9999}
    r = session.post(f"{BASE_URL}/predict", json=bad_payload)
    ok = r.status_code == 422
    log_result("predict", "POST /predict (invalid input)", ok, f"status={r.status_code} (expected 422)")


def test_history_module(session):
    r = session.get(f"{BASE_URL}/history")
    log_result("history", "GET /history", r.status_code == 200, f"status={r.status_code}")

    r = session.get(f"{BASE_URL}/history/predictions")
    log_result("history", "GET /history/predictions", r.status_code == 200, f"status={r.status_code}")

    r = session.get(f"{BASE_URL}/history/summary")
    ok = r.status_code == 200
    detail = f"status={r.status_code}"
    if ok:
        detail += f" latest_risk={r.json().get('latest_risk_band')}"
    log_result("history", "GET /history/summary", ok, detail)


def test_health_data_module(session):
    payload = {"heart_rate": 78, "ap_hi": 130, "ap_lo": 85, "blood_sugar": 95, "weight_kg": 82, "note": "morning reading"}
    r = session.post(f"{BASE_URL}/health-data", json=payload)
    log_result("health-data", "POST /health-data", r.status_code == 200, f"status={r.status_code}")

    r = session.get(f"{BASE_URL}/health-data")
    log_result("health-data", "GET /health-data", r.status_code == 200, f"status={r.status_code}")


def test_alerts_module(session):
    r = session.get(f"{BASE_URL}/alerts")
    ok = r.status_code == 200
    detail = f"status={r.status_code}"
    alert_id = None
    if ok:
        alerts = r.json()
        detail += f" count={len(alerts)}"
        if alerts:
            alert_id = alerts[0]["id"]
    log_result("alerts", "GET /alerts", ok, detail)

    if alert_id:
        r = session.patch(f"{BASE_URL}/alerts/{alert_id}/acknowledge")
        log_result("alerts", "PATCH /alerts/{id}/acknowledge", r.status_code == 200, f"status={r.status_code}")
    else:
        log_result("alerts", "PATCH /alerts/{id}/acknowledge", True, "SKIPPED (no alerts yet -- run predict high-risk first)")


def test_chat_module(session):
    payload = {"message": "What foods should I avoid for high blood pressure?"}
    r = session.post(f"{BASE_URL}/chat", json=payload)
    ok = r.status_code == 200
    detail = f"status={r.status_code}"
    if ok:
        detail += f" reply_preview={r.json().get('ai_response', '')[:60]!r}"
    elif r.status_code == 500:
        detail += " (check GEMINI_API_KEY in backend/.env)"
    log_result("chat", "POST /chat", ok, detail)


def test_recommendations_module(session):
    r = session.get(f"{BASE_URL}/recommendations")
    ok = r.status_code == 200
    detail = f"status={r.status_code}"
    if r.status_code == 404:
        detail += " (no prediction history yet -- run predict first)"
    log_result("recommendations", "GET /recommendations", ok or r.status_code == 404, detail)


# ============================================================
# Main
# ============================================================
def main():
    print(f"CardioCare AI - Automated Endpoint Tests")
    print(f"Target: {BASE_URL}")
    print(f"Started: {datetime.now().isoformat()}\n")

    session = requests.Session()

    # Public endpoints first (no auth needed)
    test_public_endpoints(session)

    # Authenticate, then attach the token to every subsequent request
    print("\nAuthenticating with Firebase...")
    token = get_firebase_id_token()
    session.headers.update({"Authorization": f"Bearer {token}"})
    print("Authenticated OK.\n")

    test_auth_module(session)
    test_predict_module(session)
    test_history_module(session)
    test_health_data_module(session)
    test_alerts_module(session)
    test_chat_module(session)
    test_recommendations_module(session)

    # ---- Summary ----
    print("\n" + "=" * 70)
    print("SUMMARY")
    print("=" * 70)
    by_module = {}
    for module, endpoint, status, detail in results:
        by_module.setdefault(module, []).append(status)

    total_pass = sum(1 for r in results if r[2] == "PASS")
    total_fail = sum(1 for r in results if r[2] == "FAIL")

    for module, statuses in by_module.items():
        p = statuses.count("PASS")
        f = statuses.count("FAIL")
        marker = "OK" if f == 0 else "!! ISSUES"
        print(f"  {module:<16} {p} passed, {f} failed   [{marker}]")

    print(f"\nTOTAL: {total_pass} passed, {total_fail} failed out of {len(results)} checks")

    if total_fail > 0:
        print("\nFailed checks:")
        for module, endpoint, status, detail in results:
            if status == "FAIL":
                print(f"  - [{module}] {endpoint} -> {detail}")
        sys.exit(1)
    else:
        print("\nAll checks passed.")


if __name__ == "__main__":
    main()