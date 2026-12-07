import 'package:dio/dio.dart';
import 'package:riverpod/riverpod.dart';

import 'AuthServiceProvider.dart';

/// Mobile OTP (Register + Forgot Password) - 2 Dec 2026
/// Seedha dio se call (Retrofit .g.dart regenerate nahi karna padta).
/// Error aaye to dio interceptor (preety.dio.dart) khud snackbar dikhata hai,
/// isliye screens mein sirf loading band karna hai.
const String kOtpApiBase = "https://admin.ascentpms.care/api/v1";

class OtpApi {
  final Dio dio;
  OtpApi(this.dio);

  /// Koi bhi format -> 10 digit (+91 / 0 hata ke). Galat ho to null.
  static String? normalizePhone(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? d : null;
  }

  /// Sahi email -> lowercase, warna null (5 Dec 2026)
  static String? normalizeEmail(String raw) {
    final e = raw.trim().toLowerCase();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? e : null;
  }

  /// Country code (jaise "91" / "+971") se India hai?
  static bool isIndiaCode(String dialCode) =>
      dialCode.replaceAll(RegExp(r'\D'), '') == '91';

  /// Server ko bhejne wala number: India -> 10 digit, bahar -> "+<code><number>". Galat -> null
  static String? phoneForServer(String dialCode, String number) {
    final code = dialCode.replaceAll(RegExp(r'\D'), '');
    final n = number.replaceAll(RegExp(r'\D'), '');
    if (code.isEmpty || code == '91') return normalizePhone(n);
    final full = "$code$n";
    if (n.length < 6 || !RegExp(r'^[1-9]\d{7,14}$').hasMatch(full)) return null;
    return "+$full";
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final res = await dio.post("$kOtpApiBase$path", data: body);
    final data = res.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  // ---------------- Register ----------------
  Future<Map<String, dynamic>> registerSendOtp(String phone) =>
      _post("/auth/register/send-otp", {"phone": phone});

  Future<Map<String, dynamic>> registerVerifyOtp(String phone, String otp) =>
      _post("/auth/register/verify-otp", {"phone": phone, "otp": otp});

  // ---------------- Register: Email OTP (5 Dec 2026) ----------------
  Future<Map<String, dynamic>> registerEmailSendOtp(String email) =>
      _post("/auth/register/email/send-otp", {"email": email});

  Future<Map<String, dynamic>> registerEmailVerifyOtp(String email, String otp) =>
      _post("/auth/register/email/verify-otp", {"email": email, "otp": otp});

  // ---------------- Profile: mobile number change (login zaroori, 4 Dec 2026) ----------------
  /// Naye number par OTP (bahar ka number "+971..." ho to OTP account ki email par jaata hai)
  Future<Map<String, dynamic>> phoneChangeSendOtp(String phone) =>
      _post("/auth/phone/send-otp", {"phone": phone});

  /// OTP sahi = number server par usi waqt badal jaata hai. data.phone = naya number
  Future<Map<String, dynamic>> phoneChangeVerifyOtp(String phone, String otp) =>
      _post("/auth/phone/verify-otp", {"phone": phone, "otp": otp});

  // ---------------- Forgot Password ----------------
  // id = Indian mobile (SMS OTP) ya email (Email OTP - 5 Dec 2026)
  static Map<String, dynamic> _idBody(String id) =>
      id.contains("@") ? {"email": id.trim().toLowerCase()} : {"phone": id};

  Future<Map<String, dynamic>> forgotSendOtp(String id) =>
      _post("/auth/forgot-password", _idBody(id));

  Future<Map<String, dynamic>> forgotVerifyOtp(String id, String otp) =>
      _post("/auth/verify-otp", {..._idBody(id), "otp": otp});

  Future<Map<String, dynamic>> resetPassword({
    required String phone,
    required String resetToken,
    int? userId,
    required String newPassword,
    required String confirmPassword,
  }) =>
      _post("/auth/reset-password", {
        "phone": phone,
        "reset_token": resetToken,
        if (userId != null) "user_id": userId,
        "new_password": newPassword,
        "confirm_password": confirmPassword,
      });
}

/// Response ke "data" map se value nikaalne ke chhote helpers
Map<String, dynamic> otpData(Map<String, dynamic> res) =>
    res["data"] is Map ? Map<String, dynamic>.from(res["data"]) : <String, dynamic>{};

int otpInt(dynamic v, [int fallback = 0]) =>
    v is int ? v : int.tryParse("${v ?? ''}") ?? fallback;

final otpApiProvider = Provider<OtpApi>((ref) {
  return OtpApi(ref.read(dioProvider));
});
