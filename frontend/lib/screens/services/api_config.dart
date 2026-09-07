/// Central place for the backend base URL, shared by every service
/// (PredictionService, HistoryService, etc). Change ONLY here.
class ApiConfig {
  // Android Emulator  -> "http://10.0.2.2:8000"
  // iOS Simulator     -> "http://127.0.0.1:8000"
  // Chrome / Web      -> "http://127.0.0.1:8000"
  // Physical phone    -> "http://<YOUR_PC_LAN_IP>:8000"  (e.g. 192.168.1.5)
  //                      Phone and PC must be on the SAME WiFi network.
  //                      Find your PC's IP with `ipconfig` (look for IPv4 Address).
  static const String baseUrl = "http://127.0.0.1:8000";
}