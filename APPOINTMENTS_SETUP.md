# Doctor–Patient Appointments Setup

## Register a doctor account

Doctor sign-up is intentionally unavailable in the app. Create the account in Firebase Authentication, then create or update `users/{doctorUid}` in Firestore with fields like:

```json
{
  "uid": "<same Firebase Auth UID>",
  "role": "doctor",
  "fullName": "Example Name",
  "email": "doctor@example.com",
  "specialization": "Cardiology",
  "bio": "Short doctor profile shown to patients.",
  "isActive": true
}
```

The API returns active doctor profiles to patient booking screens. Patient accounts receive `role: "patient"` at registration. Doctor profile role changes should be made by a trusted administrator, not by the client.

## Apply Firestore rules

Review `firestore.rules`, then publish it in Firebase Console → Firestore Database → Rules. It permits owners to use their own profile and medication/heart-rate subcollections. Root health records, predictions, appointments, slot locks, history access requests, alerts, and in-app notifications are server-only. The FastAPI Firebase Admin SDK bypasses client rules and each API route verifies the authenticated UID and role.

## Slot policy

`config.py` is the source of truth for Asia/Karachi clinic time, Monday–Saturday availability, 10:00–14:00 and 16:00–19:00 windows, 30-minute slots, and the 14-day booking window. Appointment writes use a deterministic Firestore slot-lock document inside a transaction to prevent concurrent double-booking.

## API and app

Restart FastAPI after replacing the backend source. For a physical phone, set the Flutter `ApiConfig.baseUrl` to the computer's LAN IP and keep both devices on the same network. The prediction endpoint now returns `prediction_id`; this ID is attached when a patient books directly from a Moderate/High prediction result.
