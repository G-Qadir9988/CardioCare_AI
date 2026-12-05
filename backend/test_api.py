
"""
============================================================
CardioCare AI - Automated Backend API Testing
============================================================

Updated according to:
- Notebook 08: Final Model Selection and Verification
- Notebook 09: Complete Inference Pipeline Verification

Tests:
1. Public endpoints
2. Firebase authentication
3. Prediction consistency with Notebook 09
4. Invalid prediction input rejection
5. Prediction history
6. Health data and SpO2
7. Alerts
8. AI chatbot
9. Recommendations

Final Model: Fine-Tuned LightGBM

These are software functionality tests, not clinical validation.
============================================================
"""

import os
import sys
import math
import requests

from datetime import datetime
from dotenv import load_dotenv


# ============================================================
# 1. CONFIGURATION
# ============================================================

load_dotenv(
    os.path.join(
        os.path.dirname(os.path.abspath(__file__)),
        ".env"
    )
)

BASE_URL = os.getenv(
    "TEST_BASE_URL",
    "http://127.0.0.1:8000"
).rstrip("/")

FIREBASE_WEB_API_KEY = os.getenv(
    "FIREBASE_WEB_API_KEY"
)

TEST_EMAIL = os.getenv("TEST_EMAIL")
TEST_PASSWORD = os.getenv("TEST_PASSWORD")

REQUEST_TIMEOUT = 60

EXPECTED_MODEL = "LGBMClassifier"

PROBABILITY_TOLERANCE = 0.0001

results = []


# ============================================================
# 2. TEST RESULT HELPERS
# ============================================================

def log_result(module, endpoint, ok, detail=""):

    status = "PASS" if ok else "FAIL"

    results.append(
        (module, endpoint, status, detail)
    )

    icon = "PASS" if ok else "FAIL"

    print(
        f"[{icon}] "
        f"{module:<18} "
        f"{endpoint:<38} "
        f"{detail}"
    )


def log_skip(module, endpoint, detail=""):

    results.append(
        (module, endpoint, "SKIP", detail)
    )

    print(
        f"[SKIP] "
        f"{module:<18} "
        f"{endpoint:<38} "
        f"{detail}"
    )


def print_section(title):

    print("\n" + "=" * 85)
    print(title)
    print("=" * 85)


# ============================================================
# 3. HTTP REQUEST HELPER
# ============================================================

def api_request(session, method, endpoint, **kwargs):

    kwargs.setdefault("timeout", REQUEST_TIMEOUT)

    try:

        return session.request(
            method,
            f"{BASE_URL}{endpoint}",
            **kwargs
        )

    except requests.exceptions.RequestException as e:

        print(
            f"Request failed: {method} {endpoint}"
        )

        print(f"Reason: {e}")

        return None


def safe_json(response):

    if response is None:
        return {}

    try:
        return response.json()

    except ValueError:
        return {}


# ============================================================
# 4. FIREBASE AUTHENTICATION
# ============================================================

def get_firebase_id_token():

    if not FIREBASE_WEB_API_KEY:

        print(
            "\nERROR: FIREBASE_WEB_API_KEY "
            "not found in backend/.env"
        )

        sys.exit(1)

    if not TEST_EMAIL or not TEST_PASSWORD:

        print(
            "\nERROR: Configure TEST_EMAIL and "
            "TEST_PASSWORD in backend/.env"
        )

        sys.exit(1)

    payload = {
        "email": TEST_EMAIL,
        "password": TEST_PASSWORD,
        "returnSecureToken": True,
    }

    signin_url = (
        "https://identitytoolkit.googleapis.com/v1/"
        "accounts:signInWithPassword"
        f"?key={FIREBASE_WEB_API_KEY}"
    )

    signup_url = (
        "https://identitytoolkit.googleapis.com/v1/"
        "accounts:signUp"
        f"?key={FIREBASE_WEB_API_KEY}"
    )

    try:

        response = requests.post(
            signin_url,
            json=payload,
            timeout=REQUEST_TIMEOUT
        )

        if response.status_code != 200:

            error_data = safe_json(response)

            error_message = (
                error_data.get("error", {})
                .get("message", "")
            )

            # Only attempt registration for an account
            # that Firebase explicitly reports as missing.
            if error_message == "EMAIL_NOT_FOUND":

                print(
                    "Test account not found. "
                    "Creating test account..."
                )

                response = requests.post(
                    signup_url,
                    json=payload,
                    timeout=REQUEST_TIMEOUT
                )

        if response.status_code != 200:

            print(
                "Firebase authentication failed:",
                safe_json(response).get("error", {})
            )

            print(
                "Check your dedicated Firebase test account."
            )

            sys.exit(1)

        body = response.json()

        if "idToken" not in body:

            print("Firebase ID token not returned.")

            sys.exit(1)

        return body["idToken"]

    except requests.exceptions.RequestException as e:

        print("Firebase connection failed:", type(e).__name__)

        sys.exit(1)


# ============================================================
# 5. PUBLIC ENDPOINT TESTING
# ============================================================

def test_public_endpoints(session):

    print_section("MODULE 1 - PUBLIC ENDPOINTS")

    endpoints = [
        "/",
        "/health"
    ]

    for endpoint in endpoints:

        r = api_request(
            session,
            "GET",
            endpoint
        )

        ok = (
            r is not None
            and r.status_code == 200
        )

        detail = (
            f"status={r.status_code}"
            if r is not None
            else "Connection failed"
        )

        log_result(
            "public",
            f"GET {endpoint}",
            ok,
            detail
        )


# ============================================================
# 6. AUTHENTICATION MODULE TESTING
# ============================================================

def test_auth_module(session):

    print_section("MODULE 2 - AUTHENTICATION")

    payload = {
        "full_name": "Test Patient",
        "age": 55,
        "gender": 2
    }

    r = api_request(
        session,
        "POST",
        "/auth/profile",
        json=payload
    )

    log_result(
        "auth",
        "POST /auth/profile",
        r is not None and r.status_code == 200,
        f"status={r.status_code}"
        if r is not None
        else "Connection failed"
    )

    r = api_request(
        session,
        "GET",
        "/auth/profile"
    )

    log_result(
        "auth",
        "GET /auth/profile",
        r is not None and r.status_code == 200,
        f"status={r.status_code}"
        if r is not None
        else "Connection failed"
    )

    # FCM testing is optional because a dummy token
    # cannot verify actual push notification delivery.

    test_fcm_token = os.getenv("TEST_FCM_TOKEN")

    if test_fcm_token:

        r = api_request(
            session,
            "POST",
            "/auth/fcm-token",
            json={"fcm_token": test_fcm_token}
        )

        log_result(
            "auth",
            "POST /auth/fcm-token",
            r is not None and r.status_code == 200,
            f"status={r.status_code}"
            if r is not None
            else "Connection failed"
        )

    else:

        log_skip(
            "auth",
            "POST /auth/fcm-token",
            "TEST_FCM_TOKEN not configured"
        )


# ============================================================
# 7. NOTEBOOK 09 VERIFIED PATIENT PROFILES
# ============================================================

CASE_1 = {

    "age_years": 55,
    "gender": 2,
    "height_cm": 175,
    "weight_kg": 90,
    "ap_hi": 150,
    "ap_lo": 95,
    "cholesterol": 3,
    "gluc": 2,
    "smoke": 1,
    "alco": 0,
    "active": 0

}


CASE_2 = {

    "age_years": 30,
    "gender": 2,
    "height_cm": 175,
    "weight_kg": 70,
    "ap_hi": 110,
    "ap_lo": 75,
    "cholesterol": 1,
    "gluc": 1,
    "smoke": 0,
    "alco": 0,
    "active": 1

}


CASE_3 = {

    "age_years": 45,
    "gender": 1,
    "height_cm": 165,
    "weight_kg": 78,
    "ap_hi": 135,
    "ap_lo": 85,
    "cholesterol": 2,
    "gluc": 1,
    "smoke": 0,
    "alco": 0,
    "active": 1

}


ORIGINAL_CASE_2 = {

    **CASE_1,

    "age_years": 30,
    "ap_hi": 110,
    "ap_lo": 70,
    "cholesterol": 1,
    "smoke": 0,
    "active": 1

}


# ============================================================
# 8. PREDICTION MODULE TESTING
# ============================================================

def test_predict_module(session):

    print_section(
        "MODULE 3 - LIGHTGBM PREDICTION VERIFICATION"
    )

    print(
        "Comparing backend predictions against "
        "verified Notebook 09 results.\n"
    )

    prediction_cases = [

        (
            "Case 1 - Higher-risk profile",
            CASE_1,
            0.8388,
            "High",
            1
        ),

        (
            "Case 2 - Lower-risk profile",
            CASE_2,
            0.0876,
            "Low",
            0
        ),

        (
            "Case 3 - Intermediate profile",
            CASE_3,
            0.6629,
            "High",
            1
        ),

        (
            "Original Example 2",
            ORIGINAL_CASE_2,
            0.1408,
            "Low",
            0
        )

    ]

    for (
        name,
        payload,
        expected_probability,
        expected_band,
        expected_class
    ) in prediction_cases:

        r = api_request(
            session,
            "POST",
            "/predict",
            json=payload
        )

        if r is None:

            log_result(
                "predict",
                name,
                False,
                "Connection failed"
            )

            continue

        if r.status_code != 200:

            log_result(
                "predict",
                name,
                False,
                f"status={r.status_code}, "
                f"response={r.text[:250]}"
            )

            continue

        body = safe_json(r)

        if not isinstance(body, dict):

            log_result(
                "predict",
                name,
                False,
                "Invalid response format"
            )

            continue

        actual_probability = body.get(
            "cvd_probability"
        )

        actual_band = body.get("risk_band")

        actual_class = body.get("predicted_class")

        prediction_id = body.get("prediction_id")

        prediction_id_ok = (
            isinstance(prediction_id, str)
            and bool(prediction_id.strip())
        )

        log_result(
            "prediction",
            "Firestore prediction ID",
            prediction_id_ok,
            "Prediction ID returned" if prediction_id_ok
            else "Missing or invalid prediction ID"
        )


        actual_model = body.get("model_used")

        probability_ok = False

        if isinstance(
            actual_probability,
            (int, float)
        ):

            probability_ok = math.isclose(

                actual_probability,

                expected_probability,

                abs_tol=PROBABILITY_TOLERANCE,

                rel_tol=0

            )

        risk_ok = (
            actual_band == expected_band
        )

        class_ok = (
            actual_class == expected_class
        )

        model_ok = (
            actual_model == EXPECTED_MODEL
        )

        ok = (

            probability_ok
            and risk_ok
            and class_ok
            and model_ok

        )

        detail = (

            f"Expected={expected_probability:.4f}, "

            f"Actual={actual_probability}, "

            f"Risk={actual_band}, "

            f"Class={actual_class}, "

            f"Model={actual_model}"

        )

        log_result(
            "predict",
            name,
            ok,
            detail
        )

        if not ok:

            print("       Verification details:")

            print("       Probability:", probability_ok)
            print("       Risk band:", risk_ok)
            print("       Class:", class_ok)
            print("       Model:", model_ok)


    # --------------------------------------------------------
    # Seven Notebook 09 invalid input tests
    # --------------------------------------------------------

    print("\n--- INVALID PREDICTION INPUT TESTS ---\n")

    missing_age = CASE_1.copy()

    missing_age.pop("age_years")

    invalid_cases = [

        (
            "Invalid systolic BP",
            {**CASE_1, "ap_hi": 9999}
        ),

        (
            "Invalid diastolic BP",
            {**CASE_1, "ap_lo": -20}
        ),

        (
            "Invalid gender",
            {**CASE_1, "gender": 5}
        ),

        (
            "Invalid cholesterol",
            {**CASE_1, "cholesterol": 9}
        ),

        (
            "Invalid height",
            {**CASE_1, "height_cm": 0}
        ),

        (
            "Invalid age",
            {**CASE_1, "age_years": -5}
        ),

        (
            "Missing required age",
            missing_age
        )

    ]

    for name, payload in invalid_cases:

        r = api_request(
            session,
            "POST",
            "/predict",
            json=payload
        )

        ok = (
            r is not None
            and r.status_code == 422
        )

        detail = (

            f"status={r.status_code}, expected=422"

            if r is not None

            else "Connection failed"

        )

        log_result(
            "predict-validation",
            name,
            ok,
            detail
        )


# ============================================================
# 9. PREDICTION HISTORY MODULE
# ============================================================

def test_history_module(session):

    print_section(
        "MODULE 4 - PREDICTION HISTORY"
    )

    endpoints = [

        "/history",

        "/history/predictions",

        "/history/summary"

    ]

    for endpoint in endpoints:

        r = api_request(
            session,
            "GET",
            endpoint
        )

        ok = (
            r is not None
            and r.status_code == 200
        )

        detail = (

            f"status={r.status_code}"

            if r is not None

            else "Connection failed"

        )

        if ok and endpoint == "/history/summary":

            body = safe_json(r)

            if isinstance(body, dict):

                detail += (

                    f", latest_risk="

                    f"{body.get('latest_risk_band')}"

                )

        log_result(
            "history",
            f"GET {endpoint}",
            ok,
            detail
        )


# ============================================================
# 10. HEALTH DATA AND SpO2 MODULE TESTING
# ============================================================

def test_health_data_module(session):

    print_section(
        "MODULE 5 - HEALTH DATA AND IoT SENSOR FIELDS"
    )

    # --------------------------------------------------------
    # Save complete health reading including SpO2
    # --------------------------------------------------------

    payload = {

        "heart_rate": 78,

        "spo2_percent": 98,

        "ap_hi": 130,

        "ap_lo": 85,

        "blood_sugar": 95,

        "weight_kg": 82,

        "note": "Automated CardioCare health-data test"

    }

    r = api_request(

        session,

        "POST",

        "/health-data",

        json=payload

    )

    document_id = None

    ok = (

        r is not None

        and r.status_code == 200

    )

    if ok:

        body = safe_json(r)

        if isinstance(body, dict):

            document_id = body.get("id")

        ok = bool(document_id)

    log_result(

        "health-data",

        "POST /health-data with SpO2",

        ok,

        f"document_id={document_id}, SpO2=98"

        if ok

        else "Health reading was not saved successfully"

    )

    # --------------------------------------------------------
    # Retrieve readings and verify saved Firestore values
    # --------------------------------------------------------

    r = api_request(

        session,

        "GET",

        "/health-data",

        params={"limit": 20}

    )

    get_ok = (

        r is not None

        and r.status_code == 200

    )

    log_result(

        "health-data",

        "GET /health-data",

        get_ok,

        f"status={r.status_code}"

        if r is not None

        else "Connection failed"

    )

    if get_ok and document_id:

        records = safe_json(r)

        matching_record = None

        if isinstance(records, list):

            for record in records:

                if (

                    isinstance(record, dict)

                    and record.get("id") == document_id

                ):

                    matching_record = record

                    break

        persistence_ok = (

            matching_record is not None

            and matching_record.get("heart_rate") == 78

            and matching_record.get("spo2_percent") == 98

        )

        log_result(

            "health-data",

            "Firestore persistence verification",

            persistence_ok,

            f"Saved reading={matching_record}"

        )

    else:

        log_skip(

            "health-data",

            "Firestore persistence verification",

            "Requires successful POST and GET requests"

        )

    # --------------------------------------------------------
    # Test sensor-only payload
    # --------------------------------------------------------

    sensor_payload = {

        "heart_rate": 82,

        "spo2_percent": 97,

        "note": "Simulated ESP32 MAX30102 reading"

    }

    r = api_request(

        session,

        "POST",

        "/health-data",

        json=sensor_payload

    )

    log_result(

        "health-data",

        "POST simulated sensor reading",

        r is not None and r.status_code == 200,

        f"status={r.status_code}"

        if r is not None

        else "Connection failed"

    )

    # --------------------------------------------------------
    # Invalid sensor reading tests
    # --------------------------------------------------------

    invalid_sensor_cases = [

        (
            "SpO2 above maximum",
            {"spo2_percent": 110}
        ),

        (
            "Negative SpO2",
            {"spo2_percent": -5}
        ),

        (
            "Heart rate above maximum",
            {"heart_rate": 300}
        ),

        (
            "Heart rate below minimum",
            {"heart_rate": 10}
        )

    ]

    for name, bad_payload in invalid_sensor_cases:

        r = api_request(

            session,

            "POST",

            "/health-data",

            json=bad_payload

        )

        ok = (

            r is not None

            and r.status_code == 422

        )

        log_result(

            "health-validation",

            name,

            ok,

            f"status={r.status_code}, expected=422"

            if r is not None

            else "Connection failed"

        )


# ============================================================
# 11. ALERTS MODULE TESTING
# ============================================================

def test_alerts_module(session):

    print_section("MODULE 6 - HEALTH ALERTS")

    r = api_request(
        session,
        "GET",
        "/alerts"
    )

    ok = (
        r is not None
        and r.status_code == 200
    )

    alert_id = None

    detail = (

        f"status={r.status_code}"

        if r is not None

        else "Connection failed"

    )

    if ok:

        alerts = safe_json(r)

        if isinstance(alerts, list):

            detail += f", count={len(alerts)}"

            if alerts:

                alert_id = alerts[0].get("id")

        else:

            ok = False

            detail += ", invalid alerts format"

    log_result(
        "alerts",
        "GET /alerts",
        ok,
        detail
    )

    if alert_id:

        r = api_request(

            session,

            "PATCH",

            f"/alerts/{alert_id}/acknowledge"

        )

        log_result(

            "alerts",

            "PATCH alert acknowledge",

            r is not None and r.status_code == 200,

            f"status={r.status_code}"

            if r is not None

            else "Connection failed"

        )

    else:

        log_skip(

            "alerts",

            "PATCH alert acknowledge",

            "No alert available for acknowledgement"

        )


# ============================================================
# 12. AI CHATBOT MODULE TESTING
# ============================================================

def test_chat_module(session):

    print_section("MODULE 7 - AI CHATBOT")

    payload = {

        "message":

        "What foods should I avoid for high blood pressure?"

    }

    r = api_request(

        session,

        "POST",

        "/chat",

        json=payload

    )

    ok = (

        r is not None

        and r.status_code == 200

    )

    detail = (

        f"status={r.status_code}"

        if r is not None

        else "Connection failed"

    )

    if ok:

        body = safe_json(r)

        reply = (

            body.get("ai_response", "")

            if isinstance(body, dict)

            else ""

        )

        ok = (

            isinstance(reply, str)

            and bool(reply.strip())

        )

        detail += (

            f", reply_preview={str(reply)[:80]!r}"

        )

    elif r is not None and r.status_code == 500:

        detail += (

            " - Check GEMINI_API_KEY, API quota "

            "and backend logs"

        )

    log_result(

        "chat",

        "POST /chat",

        ok,

        detail

    )


# ============================================================
# 13. RECOMMENDATIONS MODULE TESTING
# ============================================================

def test_recommendations_module(session):

    print_section(
        "MODULE 8 - HEALTH RECOMMENDATIONS"
    )

    r = api_request(

        session,

        "GET",

        "/recommendations"

    )

    ok = (

        r is not None

        and r.status_code == 200

    )

    detail = (

        f"status={r.status_code}"

        if r is not None

        else "Connection failed"

    )

    if r is not None and r.status_code == 404:

        detail += (

            " - No prediction history or "

            "recommendation record found"

        )

    log_result(

        "recommendations",

        "GET /recommendations",

        ok,

        detail

    )


# ============================================================
# 14. UNAUTHENTICATED REQUEST TESTING
# ============================================================

def test_security_module():

    print_section(
        "MODULE 9 - AUTHORIZATION VERIFICATION"
    )

    # Create a fresh session without Firebase token.

    with requests.Session() as anonymous_session:

        endpoints = [

            (
                "GET",
                "/auth/profile",
                {}
            ),

            (
                "POST",
                "/predict",
                {"json": CASE_1}
            ),

            (
                "GET",
                "/history",
                {}
            ),

            (
                "GET",
                "/health-data",
                {}
            ),

            (
                "POST",
                "/health-data",
                {
                    "json": {
                        "heart_rate": 78,
                        "spo2_percent": 98
                    }
                }
            ),

            (
                "GET",
                "/alerts",
                {}
            )

        ]

        for method, endpoint, kwargs in endpoints:

            r = api_request(

                anonymous_session,

                method,

                endpoint,

                **kwargs

            )

            ok = (

                r is not None

                and r.status_code in (401, 403)

            )

            log_result(

                "security",

                f"{method} {endpoint} without token",

                ok,

                f"status={r.status_code}, expected=401/403"

                if r is not None

                else "Connection failed"

            )


# ============================================================
# 15. FINAL TEST SUMMARY
# ============================================================

def print_summary():

    print_section("CARDIOCARE AI - FINAL TEST SUMMARY")

    by_module = {}

    for module, endpoint, status, detail in results:

        by_module.setdefault(
            module, []
        ).append(status)

    total_pass = sum(

        1 for r in results

        if r[2] == "PASS"

    )

    total_fail = sum(

        1 for r in results

        if r[2] == "FAIL"

    )

    total_skip = sum(

        1 for r in results

        if r[2] == "SKIP"

    )

    print(

        f"{'MODULE':<24}"

        f"{'PASS':<10}"

        f"{'FAIL':<10}"

        f"{'SKIP':<10}"

        f"STATUS"

    )

    print("-" * 85)

    for module, statuses in by_module.items():

        passed = statuses.count("PASS")

        failed = statuses.count("FAIL")

        skipped = statuses.count("SKIP")

        if failed:

            marker = "ISSUES FOUND"

        elif skipped:

            marker = "PARTIALLY TESTED"

        else:

            marker = "OK"

        print(

            f"{module:<24}"

            f"{passed:<10}"

            f"{failed:<10}"

            f"{skipped:<10}"

            f"{marker}"

        )

    executed_tests = total_pass + total_fail

    success_rate = (

        total_pass / executed_tests * 100

        if executed_tests

        else 0

    )

    print("\n" + "-" * 85)

    print("Total checks:", len(results))

    print("Executed checks:", executed_tests)

    print("Passed:", total_pass)

    print("Failed:", total_fail)

    print("Skipped:", total_skip)

    print(f"Executed test pass rate: {success_rate:.2f}%")

    # --------------------------------------------------------
    # Prediction consistency summary
    # --------------------------------------------------------

    prediction_checks = [

        r for r in results

        if r[0] == "predict"

    ]

    prediction_passed = sum(

        1 for r in prediction_checks

        if r[2] == "PASS"

    )

    validation_checks = [

        r for r in results

        if r[0] == "predict-validation"

    ]

    validation_passed = sum(

        1 for r in validation_checks

        if r[2] == "PASS"

    )

    print("\n--- NOTEBOOK 09 CONSISTENCY ---")

    print(

        "Prediction matching:",

        f"{prediction_passed}/4"

    )

    print(

        "Invalid prediction inputs rejected:",

        f"{validation_passed}/7"

    )

    if (

        prediction_passed == 4

        and validation_passed == 7

    ):

        print(

            "Backend prediction results match "

            "Notebook 09 verified examples."

        )

    else:

        print(

            "Backend prediction verification "

            "requires further investigation."

        )

    # --------------------------------------------------------
    # Failed tests
    # --------------------------------------------------------

    if total_fail > 0:

        print("\nFAILED CHECKS:")

        for module, endpoint, status, detail in results:

            if status == "FAIL":

                print(

                    f" - [{module}] "

                    f"{endpoint} -> {detail}"

                )

    # --------------------------------------------------------
    # Skipped tests
    # --------------------------------------------------------

    if total_skip > 0:

        print("\nSKIPPED CHECKS:")

        for module, endpoint, status, detail in results:

            if status == "SKIP":

                print(

                    f" - [{module}] "

                    f"{endpoint} -> {detail}"

                )

    print("\n" + "=" * 85)

    if total_fail == 0 and executed_tests > 0:

        print("ALL EXECUTED CHECKS PASSED")

        if total_skip:

            print(

                "Some optional or dependent checks "

                "were skipped."

            )

    else:

        print("BACKEND VERIFICATION INCOMPLETE")

    print(

        "These are technical software tests, "

        "not clinical validation."

    )

    print("=" * 85)

    return total_fail == 0 and executed_tests > 0


# ============================================================
# 16. MAIN TEST EXECUTION
# ============================================================



def test_appointments_module(session):

    print_section("APPOINTMENTS MODULE")

    for endpoint in [
        "/appointments/doctors",
        "/appointments/mine"
    ]:

        r = api_request(session, "GET", endpoint)

        ok = r is not None and r.status_code == 200

        log_result(
            "appointments",
            f"GET {endpoint}",
            ok,
            f"status={r.status_code}" if r is not None
            else "No response"
        )

    log_skip(
        "appointments",
        "Booking and doctor workflow",
        "Requires isolated patient and doctor test accounts"
    )

    log_skip(
        "appointments",
        "Prediction attachment and history consent",
        "Requires isolated appointment records"
    )


def test_notifications_module(session):

    print_section("NOTIFICATIONS MODULE")

    r = api_request(session, "GET", "/notifications")

    log_result(
        "notifications",
        "GET /notifications",
        r is not None and r.status_code == 200,
        f"status={r.status_code}" if r is not None
        else "No response"
    )

    log_skip(
        "notifications",
        "Mark notification as read",
        "Requires dedicated test notification"
    )


def test_reports_module(session):

    print_section("REPORT EXTRACTION MODULE")

    r = api_request(
        session,
        "POST",
        "/reports/extract"
    )

    log_result(
        "reports",
        "Reject missing report file",
        r is not None and r.status_code == 422,
        f"status={r.status_code}, expected=422"
        if r is not None else "No response"
    )

    log_skip(
        "reports",
        "Valid report extraction",
        "Requires synthetic report and configured AI service"
    )


def test_iot_module(session):

    print_section("ACCOUNT-BASED IOT MODULE")

    r = api_request(
        session,
        "GET",
        "/health-data/device/pairing/status"
    )

    log_result(
        "iot",
        "GET device pairing status",
        r is not None and r.status_code == 200,
        f"status={r.status_code}" if r is not None
        else "No response"
    )

    with requests.Session() as device_session:

        r = api_request(
            device_session,
            "POST",
            "/health-data/device",
            headers={"X-Device-Key": ""},
            json={
                "device_id": "automated-test-device",
                "heart_rate": 78,
                "spo2_percent": 98
            }
        )

        log_result(
            "iot",
            "Reject missing device credentials",
            r is not None and r.status_code in (401, 403),
            f"status={r.status_code}"
            if r is not None else "No response"
        )

    log_skip(
        "iot",
        "Pairing start, confirmation and removal",
        "Requires isolated test device"
    )

    log_skip(
        "iot",
        "Authenticated device reading",
        "Requires dedicated device key and pairing"
    )


def main():

    results.clear()

    print("=" * 85)

    print("CARDIOCARE AI - AUTOMATED BACKEND TESTING")

    print("=" * 85)

    print("Target:", BASE_URL)

    print("Expected model:", EXPECTED_MODEL)

    print(

        "Started:",

        datetime.now().isoformat()

    )

    print(

        "\nUse a dedicated test account and "

        "a test Firebase project where possible."

    )

    with requests.Session() as session:

        # Public API tests

        test_public_endpoints(session)

        if not any(

            r[0] == "public"
            and r[2] == "PASS"

            for r in results

        ):

            print(

                "\nBackend unavailable. "

                "Start the FastAPI server first."

            )

            print_summary()

            sys.exit(1)

        # Firebase authentication

        print_section("FIREBASE AUTHENTICATION")

        print("Authenticating test account...")

        token = get_firebase_id_token()

        session.headers.update({

            "Authorization": f"Bearer {token}"

        })

        print("Firebase authentication successful.")

        # Execute all modules

        test_auth_module(session)

        test_predict_module(session)

        test_history_module(session)

        test_health_data_module(session)

        test_alerts_module(session)

        test_chat_module(session)

        test_recommendations_module(session)


        test_appointments_module(session)
        test_notifications_module(session)
        test_reports_module(session)
        test_iot_module(session)

        test_security_module()

    # Final summary

    success = print_summary()

    sys.exit(0 if success else 1)


if __name__ == "__main__":

    main()
