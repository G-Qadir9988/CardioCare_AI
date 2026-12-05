"""Patient-doctor appointments. All sensitive reads/writes pass through this API."""
from datetime import date, datetime, time, timedelta, timezone
from hashlib import sha256
import logging
from typing import Any, Optional
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query, status
from google.cloud import firestore
from pydantic import BaseModel, Field

from config import (
    APPOINTMENT_BOOKING_DAYS, APPOINTMENT_SLOT_MINUTES,
    APPOINTMENT_TIMEZONE, APPOINTMENT_WINDOWS, APPOINTMENT_WORKDAYS,
    COLLECTION_APPOINTMENTS, COLLECTION_APPOINTMENT_SLOTS,
    COLLECTION_HISTORY_ACCESS, COLLECTION_HEALTH_DATA,
    COLLECTION_NOTIFICATIONS, COLLECTION_PREDICTIONS, COLLECTION_USERS,
)
from firebase_config import db
from modules.auth.dependencies import get_current_user
from modules.alerts.push_service import send_user_push

logger = logging.getLogger("CardioCare_AI")
router = APIRouter(prefix="/appointments", tags=["Appointments"])
LOCAL_TZ = ZoneInfo(APPOINTMENT_TIMEZONE)
ACTIVE_SLOT_STATUSES = {"pending", "accepted"}


def _uid(user: dict) -> str:
    uid = user.get("uid")
    if not uid:
        raise HTTPException(status_code=401, detail="Authenticated UID is missing.")
    return uid


def _role(uid: str) -> str:
    doc = db.collection(COLLECTION_USERS).document(uid).get()
    data = doc.to_dict() or {}
    return str(data.get("role") or "patient").lower()


def _require_patient(uid: str) -> None:
    if _role(uid) != "patient":
        raise HTTPException(status_code=403, detail="This action is for patient accounts.")


def _require_doctor(uid: str) -> None:
    if _role(uid) != "doctor":
        raise HTTPException(status_code=403, detail="Doctor account required.")


def _json_safe(value: Any) -> Any:
    if isinstance(value, dict):
        return {str(k): _json_safe(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [_json_safe(v) for v in value]
    if hasattr(value, "isoformat"):
        return value.isoformat()
    return value


def _doc_dict(snapshot) -> dict:
    return {"id": snapshot.id, **_json_safe(snapshot.to_dict() or {})}


def _display_name(data: dict, fallback: str) -> str:
    return str(data.get("fullName") or data.get("full_name") or data.get("name") or fallback)


def _doctor_name(data: dict, fallback: str = "Doctor") -> str:
    name = _display_name(data, fallback)
    return name[3:].strip() if name.lower().startswith("dr.") else name


def _slot_ref(doctor_id: str, day: str, slot: str):
    key = sha256(f"{doctor_id}|{day}|{slot}".encode()).hexdigest()
    return db.collection(COLLECTION_APPOINTMENT_SLOTS).document(key)


def _existing_active_slots(doctor_id: str, day: str) -> set[str]:
    """Recognize pre-lock appointments created before this booking API shipped."""
    docs = db.collection(COLLECTION_APPOINTMENTS).where("doctorId", "==", doctor_id).stream()
    return {
        str(data.get("timeSlot"))
        for doc in docs
        for data in [doc.to_dict() or {}]
        if data.get("appointmentDate") == day and data.get("status") in ACTIVE_SLOT_STATUSES
    }


def _parse_slot_date(day: str) -> date:
    try:
        return date.fromisoformat(day)
    except ValueError:
        raise HTTPException(status_code=422, detail="Date must use YYYY-MM-DD format.")


def _valid_slot(day: date, slot: str, *, require_future: bool = True) -> bool:
    if day.weekday() not in APPOINTMENT_WORKDAYS:
        return False
    try:
        hour, minute = (int(part) for part in slot.split(":"))
        start = time(hour, minute)
    except (ValueError, TypeError):
        return False
    if minute not in (0, 30):
        return False
    if not any(time(start_hour, 0) <= start < time(end_hour, 0)
               for start_hour, end_hour in APPOINTMENT_WINDOWS):
        return False
    if require_future:
        local_start = datetime.combine(day, start, tzinfo=LOCAL_TZ)
        now = datetime.now(LOCAL_TZ)
        if local_start <= now or day > now.date() + timedelta(days=APPOINTMENT_BOOKING_DAYS):
            return False
    return True


def _all_slots(day: date) -> list[str]:
    slots: list[str] = []
    for start_hour, end_hour in APPOINTMENT_WINDOWS:
        current = datetime.combine(day, time(start_hour, 0))
        end = datetime.combine(day, time(end_hour, 0))
        while current < end:
            slots.append(current.strftime("%H:%M"))
            current += timedelta(minutes=APPOINTMENT_SLOT_MINUTES)
    return slots


def _notify(uid: str, title: str, body: str, kind: str, appointment_id: str) -> None:
    ref = db.collection(COLLECTION_NOTIFICATIONS).document()
    ref.set({
        "userId": uid,
        "title": title,
        "body": body,
        "type": kind,
        "appointmentId": appointment_id,
        "read": False,
        "createdAt": datetime.now(timezone.utc).isoformat(),
    })
    send_user_push(uid, title, body, {
        "type": kind,
        "screen": "/notifications",
        "appointmentId": appointment_id,
    })


def _get_appointment(appointment_id: str):
    ref = db.collection(COLLECTION_APPOINTMENTS).document(appointment_id)
    snap = ref.get()
    if not snap.exists:
        raise HTTPException(status_code=404, detail="Appointment not found.")
    return ref, snap.to_dict() or {}


def _check_history_window(data: dict) -> None:
    current_status = data.get("status")
    if current_status == "accepted":
        return
    if current_status != "completed":
        raise HTTPException(status_code=403, detail="History is available only for accepted or recently completed appointments.")
    completed = data.get("completedAt")
    try:
        completed_at = datetime.fromisoformat(str(completed).replace("Z", "+00:00"))
        if completed_at.tzinfo is None:
            completed_at = completed_at.replace(tzinfo=timezone.utc)
    except (TypeError, ValueError):
        raise HTTPException(status_code=403, detail="The appointment completion date is unavailable.")
    if datetime.now(timezone.utc) - completed_at > timedelta(days=7):
        raise HTTPException(status_code=403, detail="The 7-day history access period has ended.")


class AppointmentCreate(BaseModel):
    doctor_id: str = Field(min_length=1)
    appointment_date: str
    time_slot: str
    reason: str = Field(min_length=2, max_length=500)
    symptoms: str = Field(default="", max_length=2000)
    history_consent: bool = False
    attached_prediction_id: Optional[str] = None


class DoctorDecision(BaseModel):
    action: str
    rejection_reason: Optional[str] = Field(default=None, max_length=500)


class RescheduleProposal(BaseModel):
    appointment_date: str
    time_slot: str
    message: Optional[str] = Field(default=None, max_length=500)


class RescheduleResponse(BaseModel):
    action: str  # accept | cancel


class ConsultationResultIn(BaseModel):
    diagnosis: str = Field(min_length=2, max_length=2000)
    notes: str = Field(default="", max_length=5000)
    lifestyle_suggestions: list[str] = Field(default_factory=list, max_length=20)
    prescription: list[dict[str, str]] = Field(default_factory=list, max_length=30)
    recommended_tests: list[str] = Field(default_factory=list, max_length=30)
    follow_up_date: Optional[str] = None


class HistoryAccessResponse(BaseModel):
    decision: str  # allow | deny


@router.get("/doctors")
def list_doctors(user: dict = Depends(get_current_user)):
    patient_id = _uid(user)
    _require_patient(patient_id)
    docs = db.collection(COLLECTION_USERS).where("role", "==", "doctor").stream()
    result = []
    for doc in docs:
        data = doc.to_dict() or {}
        if data.get("isActive") is False:
            continue
        result.append({
            "id": doc.id,
            "name": _doctor_name(data),
            "specialization": data.get("specialization") or data.get("specialty") or "Cardiology",
            "bio": data.get("bio") or "CardioCare AI registered doctor.",
        })
    return sorted(result, key=lambda item: item["name"].lower())


@router.get("/slots")
def list_slots(
    doctor_id: str = Query(min_length=1),
    appointment_date: str = Query(alias="date"),
    user: dict = Depends(get_current_user),
):
    _require_patient(_uid(user))
    day = _parse_slot_date(appointment_date)
    today = datetime.now(LOCAL_TZ).date()
    if day < today or day > today + timedelta(days=APPOINTMENT_BOOKING_DAYS):
        raise HTTPException(status_code=422, detail="Choose a date within the next 14 days.")
    doctor = db.collection(COLLECTION_USERS).document(doctor_id).get()
    if not doctor.exists or (doctor.to_dict() or {}).get("role") != "doctor":
        raise HTTPException(status_code=404, detail="Doctor not found.")
    items = []
    active_slots = _existing_active_slots(doctor_id, appointment_date)
    for slot in _all_slots(day):
        if not _valid_slot(day, slot):
            continue
        lock = _slot_ref(doctor_id, appointment_date, slot).get()
        lock_data = lock.to_dict() or {} if lock.exists else {}
        booked = (lock.exists and lock_data.get("active") is True) or slot in active_slots
        items.append({"time": slot, "available": not booked})
    return {"date": appointment_date, "slots": items}


@router.post("", status_code=201)
def book_appointment(payload: AppointmentCreate, user: dict = Depends(get_current_user)):
    patient_id = _uid(user)
    _require_patient(patient_id)
    day = _parse_slot_date(payload.appointment_date)
    if not _valid_slot(day, payload.time_slot):
        raise HTTPException(status_code=422, detail="This date or time is outside clinic hours or the 14-day booking window.")
    doctor_snap = db.collection(COLLECTION_USERS).document(payload.doctor_id).get()
    if not doctor_snap.exists or (doctor_snap.to_dict() or {}).get("role") != "doctor":
        raise HTTPException(status_code=404, detail="Doctor not found.")
    doctor_data = doctor_snap.to_dict() or {}
    if payload.time_slot in _existing_active_slots(payload.doctor_id, payload.appointment_date):
        raise HTTPException(status_code=409, detail="That appointment slot is already booked. Please choose another time.")
    patient_snap = db.collection(COLLECTION_USERS).document(patient_id).get()
    patient_data = patient_snap.to_dict() or {}
    if payload.attached_prediction_id:
        prediction = db.collection(COLLECTION_PREDICTIONS).document(payload.attached_prediction_id).get()
        if not prediction.exists or (prediction.to_dict() or {}).get("uid") != patient_id:
            raise HTTPException(status_code=422, detail="Attached prediction does not belong to this patient.")

    appt_ref = db.collection(COLLECTION_APPOINTMENTS).document()
    lock_ref = _slot_ref(payload.doctor_id, payload.appointment_date, payload.time_slot)
    now = datetime.now(timezone.utc).isoformat()
    appointment = {
        "patientId": patient_id,
        "patientName": _display_name(patient_data, user.get("email", "Patient")),
        "doctorId": payload.doctor_id,
        "doctorName": _doctor_name(doctor_data),
        "doctorSpecialization": doctor_data.get("specialization") or doctor_data.get("specialty") or "Cardiology",
        "appointmentDate": payload.appointment_date,
        "timeSlot": payload.time_slot,
        "reason": payload.reason.strip(),
        "symptoms": payload.symptoms.strip(),
        "historyConsent": payload.history_consent,
        "attachedPredictionId": payload.attached_prediction_id,
        "status": "pending",
        "createdAt": now,
        "updatedAt": now,
    }
    transaction = db.transaction()

    @firestore.transactional
    def _create(tx):
        lock = lock_ref.get(transaction=tx)
        if lock.exists and (lock.to_dict() or {}).get("active") is True:
            raise HTTPException(status_code=409, detail="That appointment slot was just booked. Please choose another time.")
        tx.create(appt_ref, appointment)
        tx.set(lock_ref, {"active": True, "appointmentId": appt_ref.id, "doctorId": payload.doctor_id,
                          "appointmentDate": payload.appointment_date, "timeSlot": payload.time_slot})
    _create(transaction)
    _notify(payload.doctor_id, "New appointment request", f"{appointment['patientName']} requested {payload.appointment_date} at {payload.time_slot}.", "appointment_pending", appt_ref.id)
    return {"id": appt_ref.id, **appointment}


@router.get("/mine")
def list_my_appointments(user: dict = Depends(get_current_user)):
    uid = _uid(user)
    role = _role(uid)
    if role == "doctor":
        field = "doctorId"
    elif role == "patient":
        field = "patientId"
    else:
        raise HTTPException(status_code=403, detail="Unsupported account role.")
    docs = db.collection(COLLECTION_APPOINTMENTS).where(field, "==", uid).stream()
    rows = [_doc_dict(doc) for doc in docs]
    rows.sort(key=lambda row: f"{row.get('appointmentDate', '')} {row.get('timeSlot', '')}")
    return rows


@router.post("/{appointment_id}/respond")
def doctor_respond(appointment_id: str, payload: DoctorDecision, user: dict = Depends(get_current_user)):
    doctor_id = _uid(user)
    _require_doctor(doctor_id)
    action = payload.action.lower()
    if action not in {"accept", "reject"}:
        raise HTTPException(status_code=422, detail="Action must be accept or reject.")
    appt_ref, current = _get_appointment(appointment_id)
    if current.get("doctorId") != doctor_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another doctor.")
    if current.get("status") != "pending":
        raise HTTPException(status_code=409, detail="Only pending requests can be accepted or rejected.")
    if action == "reject" and not (payload.rejection_reason or "").strip():
        raise HTTPException(status_code=422, detail="Please provide a reason for rejection.")
    status_value = "accepted" if action == "accept" else "rejected"
    update = {"status": status_value, "updatedAt": datetime.now(timezone.utc).isoformat()}
    lock_ref = _slot_ref(current["doctorId"], current["appointmentDate"], current["timeSlot"])
    if action == "reject":
        update["rejectionReason"] = payload.rejection_reason.strip()
    transaction = db.transaction()

    @firestore.transactional
    def _decide(tx):
        snap = appt_ref.get(transaction=tx)
        slot_lock = lock_ref.get(transaction=tx)
        latest = snap.to_dict() or {} if snap.exists else {}
        if not snap.exists or latest.get("doctorId") != doctor_id:
            raise HTTPException(status_code=404, detail="Appointment not found.")
        if latest.get("status") != "pending":
            raise HTTPException(status_code=409, detail="This request has already been handled.")
        if action == "reject" and slot_lock.exists:
            tx.delete(lock_ref)
        tx.update(appt_ref, update)
    _decide(transaction)
    _notify(current["patientId"], f"Appointment {status_value}",
            f"Dr. {current.get('doctorName', 'your doctor')} {status_value} your appointment request." +
            (f" Reason: {payload.rejection_reason.strip()}" if action == "reject" else ""),
            f"appointment_{status_value}", appointment_id)
    return {"id": appointment_id, **current, **update}


@router.post("/{appointment_id}/reschedule")
def propose_reschedule(appointment_id: str, payload: RescheduleProposal, user: dict = Depends(get_current_user)):
    doctor_id = _uid(user)
    _require_doctor(doctor_id)
    day = _parse_slot_date(payload.appointment_date)
    if not _valid_slot(day, payload.time_slot):
        raise HTTPException(status_code=422, detail="Proposed time is outside clinic hours or the 14-day window.")
    appt_ref, current = _get_appointment(appointment_id)
    if current.get("doctorId") != doctor_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another doctor.")
    if current.get("status") not in {"pending", "accepted"}:
        raise HTTPException(status_code=409, detail="This appointment cannot be rescheduled now.")
    if payload.time_slot in _existing_active_slots(doctor_id, payload.appointment_date) and not (
        current.get("appointmentDate") == payload.appointment_date and current.get("timeSlot") == payload.time_slot
    ):
        raise HTTPException(status_code=409, detail="The proposed slot is already booked.")
    old_lock = _slot_ref(doctor_id, current["appointmentDate"], current["timeSlot"])
    new_lock = _slot_ref(doctor_id, payload.appointment_date, payload.time_slot)
    transaction = db.transaction()
    update = {
        "status": "reschedule_proposed",
        "proposedDate": payload.appointment_date,
        "proposedTimeSlot": payload.time_slot,
        "rescheduleMessage": (payload.message or "").strip(),
        "updatedAt": datetime.now(timezone.utc).isoformat(),
    }

    @firestore.transactional
    def _propose(tx):
        appt = appt_ref.get(transaction=tx)
        if not appt.exists or (appt.to_dict() or {}).get("doctorId") != doctor_id:
            raise HTTPException(status_code=404, detail="Appointment not found.")
        if (appt.to_dict() or {}).get("status") not in {"pending", "accepted"}:
            raise HTTPException(status_code=409, detail="This appointment can no longer be rescheduled.")
        lock = new_lock.get(transaction=tx)
        lock_data = lock.to_dict() or {} if lock.exists else {}
        if new_lock.path != old_lock.path and lock.exists and lock_data.get("active") is True:
            raise HTTPException(status_code=409, detail="The proposed slot is already booked.")
        tx.set(new_lock, {"active": True, "appointmentId": appointment_id, "doctorId": doctor_id,
                          "appointmentDate": payload.appointment_date, "timeSlot": payload.time_slot})
        if new_lock.path != old_lock.path:
            tx.delete(old_lock)
        tx.update(appt_ref, update)
    _propose(transaction)
    _notify(current["patientId"], "New appointment time proposed",
            f"Your doctor proposed {payload.appointment_date} at {payload.time_slot}. Please respond in My Appointments.",
            "appointment_reschedule_proposed", appointment_id)
    return {"id": appointment_id, **current, **update}


@router.post("/{appointment_id}/reschedule-response")
def respond_to_reschedule(appointment_id: str, payload: RescheduleResponse, user: dict = Depends(get_current_user)):
    patient_id = _uid(user)
    _require_patient(patient_id)
    action = payload.action.lower()
    if action not in {"accept", "cancel"}:
        raise HTTPException(status_code=422, detail="Action must be accept or cancel.")
    appt_ref, current = _get_appointment(appointment_id)
    if current.get("patientId") != patient_id or current.get("status") != "reschedule_proposed":
        raise HTTPException(status_code=403, detail="No reschedule proposal is available for this patient.")
    proposed_date = current["proposedDate"]
    proposed_slot = current["proposedTimeSlot"]
    lock_ref = _slot_ref(current["doctorId"], proposed_date, proposed_slot)
    update = {"updatedAt": datetime.now(timezone.utc).isoformat()}
    if action == "accept":
        update.update({"status": "accepted", "appointmentDate": proposed_date, "timeSlot": proposed_slot})
    else:
        update["status"] = "cancelled"
        update["cancelledBy"] = "patient"
    transaction = db.transaction()

    @firestore.transactional
    def _respond(tx):
        appt = appt_ref.get(transaction=tx)
        lock = lock_ref.get(transaction=tx)
        if not appt.exists or (appt.to_dict() or {}).get("patientId") != patient_id:
            raise HTTPException(status_code=404, detail="Appointment not found.")
        if (appt.to_dict() or {}).get("status") != "reschedule_proposed":
            raise HTTPException(status_code=409, detail="This reschedule proposal is no longer active.")
        if action == "cancel":
            if lock.exists:
                tx.delete(lock_ref)
        transaction_update = dict(update)
        if action == "accept":
            transaction_update.update({
                "proposedDate": firestore.DELETE_FIELD,
                "proposedTimeSlot": firestore.DELETE_FIELD,
                "rescheduleMessage": firestore.DELETE_FIELD,
            })
        tx.update(appt_ref, transaction_update)
    _respond(transaction)
    _notify(current["doctorId"], "Patient responded to proposed time",
            "The patient accepted the new appointment time." if action == "accept" else "The patient cancelled the appointment.",
            "appointment_reschedule_response", appointment_id)
    response_data = {"id": appointment_id, **current, **update}
    if action == "accept":
        for field in ("proposedDate", "proposedTimeSlot", "rescheduleMessage"):
            response_data.pop(field, None)
    return response_data


@router.post("/{appointment_id}/cancel")
def cancel_appointment(appointment_id: str, user: dict = Depends(get_current_user)):
    patient_id = _uid(user)
    _require_patient(patient_id)
    appt_ref, current = _get_appointment(appointment_id)
    if current.get("patientId") != patient_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another patient.")
    if current.get("status") not in {"pending", "accepted"}:
        raise HTTPException(status_code=409, detail="Only pending or accepted appointments can be cancelled.")
    lock_ref = _slot_ref(current["doctorId"], current["appointmentDate"], current["timeSlot"])
    transaction = db.transaction()
    update = {"status": "cancelled", "cancelledBy": "patient", "updatedAt": datetime.now(timezone.utc).isoformat()}

    @firestore.transactional
    def _cancel(tx):
        appt = appt_ref.get(transaction=tx)
        lock = lock_ref.get(transaction=tx)
        if not appt.exists or (appt.to_dict() or {}).get("patientId") != patient_id:
            raise HTTPException(status_code=404, detail="Appointment not found.")
        if (appt.to_dict() or {}).get("status") not in {"pending", "accepted"}:
            raise HTTPException(status_code=409, detail="This appointment can no longer be cancelled.")
        if lock.exists:
            tx.delete(lock_ref)
        tx.update(appt_ref, update)
    _cancel(transaction)
    _notify(current["doctorId"], "Appointment cancelled", f"{current.get('patientName', 'A patient')} cancelled the appointment on {current.get('appointmentDate')}.", "appointment_cancelled", appointment_id)
    return {"id": appointment_id, **current, **update}


@router.post("/{appointment_id}/consultation")
def save_consultation(appointment_id: str, payload: ConsultationResultIn, user: dict = Depends(get_current_user)):
    doctor_id = _uid(user)
    _require_doctor(doctor_id)
    appt_ref, current = _get_appointment(appointment_id)
    if current.get("doctorId") != doctor_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another doctor.")
    if current.get("status") != "accepted":
        raise HTTPException(status_code=409, detail="Only accepted appointments can be completed.")
    if payload.follow_up_date:
        _parse_slot_date(payload.follow_up_date)
    result = {
        "diagnosis": payload.diagnosis.strip(),
        "notes": payload.notes.strip(),
        "lifestyleSuggestions": [item.strip() for item in payload.lifestyle_suggestions if item.strip()],
        "prescription": payload.prescription,
        "recommendedTests": [item.strip() for item in payload.recommended_tests if item.strip()],
        "followUpDate": payload.follow_up_date,
        "completedAt": datetime.now(timezone.utc).isoformat(),
    }
    update = {"status": "completed", "consultation": result, "completedAt": result["completedAt"], "updatedAt": result["completedAt"]}
    lock_ref = _slot_ref(doctor_id, current["appointmentDate"], current["timeSlot"])
    transaction = db.transaction()

    @firestore.transactional
    def _complete(tx):
        snap = appt_ref.get(transaction=tx)
        lock = lock_ref.get(transaction=tx)
        latest = snap.to_dict() or {} if snap.exists else {}
        if not snap.exists or latest.get("doctorId") != doctor_id:
            raise HTTPException(status_code=404, detail="Appointment not found.")
        if latest.get("status") != "accepted":
            raise HTTPException(status_code=409, detail="This appointment is no longer ready for consultation completion.")
        if lock.exists:
            tx.delete(lock_ref)
        tx.update(appt_ref, update)
    _complete(transaction)
    _notify(current["patientId"], "Consultation summary is ready", "Your doctor saved consultation notes and recommendations. Open My Appointments to review them.", "consultation_completed", appointment_id)
    return {"id": appointment_id, **current, **update}


@router.post("/{appointment_id}/history-access-request")
def request_history_access(appointment_id: str, user: dict = Depends(get_current_user)):
    doctor_id = _uid(user)
    _require_doctor(doctor_id)
    appt_ref, appointment = _get_appointment(appointment_id)
    if appointment.get("doctorId") != doctor_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another doctor.")
    _check_history_window(appointment)
    if appointment.get("historyConsent") is True:
        return {"status": "already_consented"}
    approved = db.collection(COLLECTION_HISTORY_ACCESS).where("appointmentId", "==", appointment_id).where("doctorId", "==", doctor_id).where("status", "==", "approved").limit(1).stream()
    if next(approved, None):
        return {"status": "approved"}
    existing = db.collection(COLLECTION_HISTORY_ACCESS).where("appointmentId", "==", appointment_id).where("status", "==", "pending").limit(1).stream()
    if next(existing, None):
        return {"status": "pending"}
    request_ref = db.collection(COLLECTION_HISTORY_ACCESS).document()
    request_ref.set({"appointmentId": appointment_id, "patientId": appointment["patientId"], "doctorId": doctor_id,
                     "status": "pending", "createdAt": datetime.now(timezone.utc).isoformat()})
    _notify(appointment["patientId"], "Doctor requested health history access", f"{appointment.get('doctorName', 'Your doctor')} requested access to your health history. You can allow or deny this in My Appointments.", "history_access_requested", appointment_id)
    return {"status": "pending", "request_id": request_ref.id}


@router.get("/{appointment_id}/history-access")
def get_history_access_status(appointment_id: str, user: dict = Depends(get_current_user)):
    patient_id = _uid(user)
    _require_patient(patient_id)
    _, appointment = _get_appointment(appointment_id)
    if appointment.get("patientId") != patient_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another patient.")
    requests = list(db.collection(COLLECTION_HISTORY_ACCESS).where("appointmentId", "==", appointment_id).where("patientId", "==", patient_id).stream())
    requests.sort(key=lambda row: str((row.to_dict() or {}).get("createdAt", "")), reverse=True)
    latest = requests[0].to_dict() if requests else None
    return {"historyConsent": appointment.get("historyConsent") is True,
            "historyAccessGranted": appointment.get("historyAccessGranted") is True,
            "requestStatus": (latest or {}).get("status")}


@router.post("/{appointment_id}/history-access-response")
def respond_to_history_request(appointment_id: str, payload: HistoryAccessResponse, user: dict = Depends(get_current_user)):
    patient_id = _uid(user)
    _require_patient(patient_id)
    decision = payload.decision.lower()
    if decision not in {"allow", "deny"}:
        raise HTTPException(status_code=422, detail="Decision must be allow or deny.")
    appt_ref, appointment = _get_appointment(appointment_id)
    if appointment.get("patientId") != patient_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another patient.")
    _check_history_window(appointment)
    requests = list(db.collection(COLLECTION_HISTORY_ACCESS).where("appointmentId", "==", appointment_id).where("patientId", "==", patient_id).where("status", "==", "pending").stream())
    if not requests:
        raise HTTPException(status_code=404, detail="No pending history access request.")
    new_status = "approved" if decision == "allow" else "denied"
    for request_doc in requests:
        request_doc.reference.update({"status": new_status, "respondedAt": datetime.now(timezone.utc).isoformat()})
    appt_ref.update({"historyAccessGranted": decision == "allow", "updatedAt": datetime.now(timezone.utc).isoformat()})
    response_text = "allowed" if decision == "allow" else "denied"
    _notify(appointment["doctorId"], f"Patient {response_text} history access", f"The patient {response_text} the health history access request.", f"history_access_{new_status}", appointment_id)
    return {"status": new_status}


@router.get("/{appointment_id}/patient-history")
def read_patient_history(appointment_id: str, user: dict = Depends(get_current_user)):
    doctor_id = _uid(user)
    _require_doctor(doctor_id)
    _, appointment = _get_appointment(appointment_id)
    if appointment.get("doctorId") != doctor_id:
        raise HTTPException(status_code=403, detail="This appointment belongs to another doctor.")
    _check_history_window(appointment)
    consented = appointment.get("historyConsent") is True
    if not consented:
        approvals = db.collection(COLLECTION_HISTORY_ACCESS).where("appointmentId", "==", appointment_id).where("patientId", "==", appointment.get("patientId")).where("doctorId", "==", doctor_id).where("status", "==", "approved").limit(1).stream()
        if next(approvals, None) is None:
            raise HTTPException(status_code=403, detail="Patient consent is required before viewing health history.")

    patient_id = appointment["patientId"]
    profile = db.collection(COLLECTION_USERS).document(patient_id).get().to_dict() or {}
    predictions = [_doc_dict(doc) for doc in db.collection(COLLECTION_PREDICTIONS).where("uid", "==", patient_id).stream()]
    predictions.sort(key=lambda item: str(item.get("created_at") or item.get("createdAt") or ""), reverse=True)
    health_rows = [_doc_dict(doc) for doc in db.collection(COLLECTION_HEALTH_DATA).where("uid", "==", patient_id).stream()]
    health_rows.sort(key=lambda item: str(item.get("created_at") or item.get("createdAt") or ""), reverse=True)
    latest_prediction = predictions[0] if predictions else {}
    latest_inputs = latest_prediction.get("inputs") or latest_prediction.get("input") or {}
    latest_health = health_rows[0] if health_rows else {}

    heart_rows = list(db.collection(COLLECTION_USERS).document(patient_id).collection("heart_rate_log").stream())
    heart_values = [float((doc.to_dict() or {}).get("value")) for doc in heart_rows if isinstance((doc.to_dict() or {}).get("value"), (int, float))]
    heart_average = round(sum(heart_values) / len(heart_values), 1) if heart_values else latest_health.get("heart_rate")
    meds = [_doc_dict(doc) for doc in db.collection(COLLECTION_USERS).document(patient_id).collection("medications").stream()]
    predictions_out = [{
        "createdAt": row.get("created_at") or row.get("createdAt"),
        "riskBand": row.get("risk_band"),
        "cvdProbability": row.get("cvd_probability"),
        "inputs": row.get("inputs") or row.get("input") or {},
    } for row in predictions[:20]]
    return {
        "patient": {"age": profile.get("age"), "gender": profile.get("gender")},
        "predictions": predictions_out,
        "riskTrend": [{"date": row.get("createdAt"), "riskBand": row.get("riskBand"), "probability": row.get("cvdProbability")} for row in predictions_out],
        "latestVitals": {
            "bloodPressureSystolic": latest_health.get("ap_hi", latest_inputs.get("ap_hi")),
            "bloodPressureDiastolic": latest_health.get("ap_lo", latest_inputs.get("ap_lo")),
            "weightKg": latest_health.get("weight_kg", latest_inputs.get("weight_kg")),
            "heightCm": latest_inputs.get("height_cm"),
            "cholesterol": latest_inputs.get("cholesterol"),
            "glucose": latest_health.get("blood_sugar", latest_inputs.get("gluc")),
            "heartRateAverage": heart_average,
        },
        "medications": [{k: v for k, v in item.items() if k not in {"id"}} for item in meds],
    }
