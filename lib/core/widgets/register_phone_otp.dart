import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import 'package:property_care/core/AuthService/OtpApi.dart';
import 'package:property_care/core/Utils/showMessage.dart';

/// Register form ke andar hi OTP (5 Dec 2026) - Mobile (sirf India) aur Email dono.
/// Field ke aage "Verify" -> OTP bheja -> neeche OTP box -> sahi OTP = verified (green).
/// Verify hote hi [onVerified] (token, value) - Register screen isi token se account banata hai.
/// Value badli (ya [hidden] hua) to verification hat jaata hai ([onUnverified]).
///  - isEmail: true = email OTP (phoneController mein email hai)
///  - hidden: true = Verify button nahi (jaise bahar ka number) + [hiddenNote]
class RegisterPhoneOtp extends ConsumerStatefulWidget {
  final TextEditingController phoneController;
  final Widget phoneField;
  final void Function(String token, String value) onVerified;
  final VoidCallback? onUnverified;
  final bool isEmail;
  final bool hidden;
  final String? hiddenNote;

  const RegisterPhoneOtp({
    super.key,
    required this.phoneController,
    required this.phoneField,
    required this.onVerified,
    this.onUnverified,
    this.isEmail = false,
    this.hidden = false,
    this.hiddenNote,
  });

  @override
  ConsumerState<RegisterPhoneOtp> createState() => RegisterPhoneOtpState();
}

enum _OtpStage { idle, sent, verified }

class RegisterPhoneOtpState extends ConsumerState<RegisterPhoneOtp> {
  static const Color _dark = Color(0xFF101C16);
  static const Color _green = Color(0xFF15803D);

  final TextEditingController _otpController = TextEditingController();
  _OtpStage _stage = _OtpStage.idle;
  bool _sending = false;
  bool _verifying = false;
  String? _phone10; // jis number / email par OTP gaya / verify hua
  String _masked = "";
  String? _debugOtp; // sirf staging (SMS_DRIVER=log)
  Timer? _timer;
  int _seconds = 0;

  bool get isVerified => _stage == _OtpStage.verified;

  @override
  void initState() {
    super.initState();
    widget.phoneController.addListener(_onPhoneChanged);
  }

  @override
  void didUpdateWidget(covariant RegisterPhoneOtp oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Country badal ke bahar ka number hua -> mobile verification hatao
    if (widget.hidden && !oldWidget.hidden && _stage != _OtpStage.idle) {
      final wasVerified = _stage == _OtpStage.verified;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        reset();
        if (wasVerified) widget.onUnverified?.call();
      });
    }
  }

  String? _normalize(String raw) =>
      widget.isEmail ? OtpApi.normalizeEmail(raw) : OtpApi.normalizePhone(raw);

  @override
  void dispose() {
    widget.phoneController.removeListener(_onPhoneChanged);
    _timer?.cancel();
    _otpController.dispose();
    super.dispose();
  }

  /// Bahar se reset (jaise register par "verification expired")
  void reset() {
    if (!mounted) return;
    _timer?.cancel();
    _otpController.clear();
    setState(() {
      _stage = _OtpStage.idle;
      _phone10 = null;
      _debugOtp = null;
      _seconds = 0;
    });
  }

  void _onPhoneChanged() {
    if (_stage == _OtpStage.idle) return;
    final now = _normalize(widget.phoneController.text.trim());
    if (now != _phone10) {
      final wasVerified = _stage == _OtpStage.verified;
      reset();
      if (wasVerified) widget.onUnverified?.call();
    }
  }

  void _startTimer(int from) {
    _timer?.cancel();
    setState(() => _seconds = from);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_seconds > 0) {
        setState(() => _seconds--);
      } else {
        t.cancel();
      }
    });
  }

  Future<void> _send() async {
    if (_sending) return;
    FocusScope.of(context).unfocus();
    final phone10 = _normalize(widget.phoneController.text.trim());
    if (phone10 == null) {
      showErrorSnackBar(
        widget.isEmail
            ? "Please enter a valid email address"
            : "Please enter a valid 10-digit Indian mobile number",
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final api = ref.read(otpApiProvider);
      final res = widget.isEmail
          ? await api.registerEmailSendOtp(phone10)
          : await api.registerSendOtp(phone10);
      if (res["status"] == true && mounted) {
        final data = otpData(res);
        _otpController.clear();
        setState(() {
          _stage = _OtpStage.sent;
          _phone10 = phone10;
          _masked = (data["email_masked"] ?? data["phone_masked"])?.toString() ??
              (widget.isEmail ? phone10 : "+91 $phone10");
          _debugOtp = data["debug_otp"]?.toString();
        });
        _startTimer(otpInt(data["resend_after"], 30));
        showSuccessSnackBar(res["message"]?.toString() ?? "OTP sent");
      }
    } catch (e) {
      log(e.toString()); // error snackbar dio interceptor dikhata hai
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    if (_verifying || _phone10 == null) return;
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      showErrorSnackBar("Please enter complete 6-digit OTP");
      return;
    }
    setState(() => _verifying = true);
    try {
      final api = ref.read(otpApiProvider);
      final res = widget.isEmail
          ? await api.registerEmailVerifyOtp(_phone10!, otp)
          : await api.registerVerifyOtp(_phone10!, otp);
      if (res["status"] != true) {
        _otpController.clear();
        return;
      }
      final token = (otpData(res)[widget.isEmail ? "email_verify_token" : "phone_verify_token"] ?? "").toString();
      if (token.isEmpty) {
        showErrorSnackBar("Verification failed. Please try again.");
        return;
      }
      _timer?.cancel();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      setState(() => _stage = _OtpStage.verified);
      widget.onVerified(token, _phone10!);
    } catch (e) {
      log(e.toString());
      _otpController.clear();
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  TextStyle _t(double size, {FontWeight w = FontWeight.w500, Color c = _dark}) =>
      GoogleFonts.outfit(fontSize: size.sp, fontWeight: w, color: c, letterSpacing: -0.2);

  PinTheme _pin(Color border) => PinTheme(
        width: 44.w,
        height: 48.h,
        textStyle: _t(18, w: FontWeight.w600),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6.r),
          border: Border.all(color: border, width: 1),
        ),
      );

  Widget _verifyButton() {
    if (_stage == _OtpStage.verified) {
      return Container(
        height: 48.h,
        padding: EdgeInsets.symmetric(horizontal: 10.w),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.1),
          border: Border.all(color: _green),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified, color: _green, size: 18.sp),
            SizedBox(width: 4.w),
            Text("Verified", style: _t(14, w: FontWeight.w600, c: _green)),
          ],
        ),
      );
    }
    final sent = _stage == _OtpStage.sent;
    return SizedBox(
      height: 48.h,
      child: ElevatedButton(
        onPressed: (_sending || sent) ? null : _send,
        style: ElevatedButton.styleFrom(
          backgroundColor: _dark,
          disabledBackgroundColor: _dark.withValues(alpha: 0.35),
          elevation: 0,
          padding: EdgeInsets.symmetric(horizontal: 14.w),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        ),
        child: _sending
            ? SizedBox(
                width: 16.w,
                height: 16.w,
                child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
              )
            : Text(sent ? "Sent" : "Verify", style: _t(14, w: FontWeight.w600, c: Colors.white)),
      ),
    );
  }

  Widget _otpBox() {
    return Container(
      margin: EdgeInsets.only(top: 10.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFC8C8C1)),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Enter the OTP sent to $_masked", style: _t(14)),
          if (_debugOtp != null && _debugOtp!.isNotEmpty) ...[
            SizedBox(height: 4.h),
            Text("Test OTP: $_debugOtp", style: _t(12, c: const Color(0xFFB45309))),
          ],
          SizedBox(height: 10.h),
          Pinput(
            length: 6,
            controller: _otpController,
            keyboardType: TextInputType.number,
            defaultPinTheme: _pin(const Color(0xFFC8C8C1)),
            focusedPinTheme: _pin(_dark),
            onCompleted: (_) => _verify(),
          ),
          SizedBox(height: 10.h),
          Row(
            children: [
              Expanded(
                child: _seconds > 0
                    ? Text("Resend OTP in ${_seconds}s", style: _t(13, c: const Color.fromRGBO(0, 0, 0, 0.55)))
                    : GestureDetector(
                        onTap: _sending
                            ? null
                            : () {
                                setState(() => _stage = _OtpStage.idle);
                                _send();
                              },
                        child: Text(
                          "Resend OTP",
                          style: _t(13, w: FontWeight.w600).copyWith(decoration: TextDecoration.underline),
                        ),
                      ),
              ),
              SizedBox(
                height: 38.h,
                child: ElevatedButton(
                  onPressed: _verifying ? null : _verify,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _dark,
                    elevation: 0,
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
                  ),
                  child: _verifying
                      ? SizedBox(
                          width: 16.w,
                          height: 16.w,
                          child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
                        )
                      : Text("Verify OTP", style: _t(14, w: FontWeight.w600, c: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hidden) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.phoneField,
          if (widget.hiddenNote != null && widget.hiddenNote!.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: 6.h),
              child: Text(widget.hiddenNote!, style: _t(12.5, c: const Color.fromRGBO(0, 0, 0, 0.6))),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: widget.phoneField),
            SizedBox(width: 8.w),
            _verifyButton(),
          ],
        ),
        if (_stage == _OtpStage.sent) _otpBox(),
        if (_stage == _OtpStage.verified)
          Padding(
            padding: EdgeInsets.only(top: 6.h),
            child: Text(
              widget.isEmail ? "Email verified" : "Mobile number verified",
              style: _t(13, c: _green),
            ),
          ),
      ],
    );
  }
}
