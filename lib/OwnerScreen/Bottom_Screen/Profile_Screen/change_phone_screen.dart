import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import 'package:property_care/core/AuthService/OtpApi.dart';
import 'package:property_care/core/Utils/showMessage.dart';
import 'package:property_care/core/constant/appColor.dart';

/// Profile se mobile number change - OTP ke saath (4 Dec 2026).
/// Step 1: naya number -> OTP. Step 2: OTP sahi -> number server par badal gaya.
/// Navigator.pop(context, naya_number) - Edit Profile screen apna field update karta hai.
class ChangePhoneScreen extends ConsumerStatefulWidget {
  final String currentPhone;
  const ChangePhoneScreen({super.key, required this.currentPhone});

  @override
  ConsumerState<ChangePhoneScreen> createState() => _ChangePhoneScreenState();
}

class _ChangePhoneScreenState extends ConsumerState<ChangePhoneScreen> {
  final TextEditingController phoneController = TextEditingController();
  // Country code (5 Dec 2026): +91 = OTP naye number par SMS, bahar ka = OTP account ki email par
  final TextEditingController dialController = TextEditingController(text: "+91");
  final TextEditingController otpController = TextEditingController();
  bool otpStep = false;
  bool isSending = false;
  bool isVerifying = false;
  String phone10 = "";
  String phoneMasked = "";
  String? debugOtp;
  Timer? timer;
  int seconds = 0;

  @override
  void dispose() {
    timer?.cancel();
    phoneController.dispose();
    dialController.dispose();
    otpController.dispose();
    super.dispose();
  }

  void startTimer(int from) {
    timer?.cancel();
    setState(() => seconds = from);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (seconds > 0) {
        setState(() => seconds--);
      } else {
        t.cancel();
      }
    });
  }

  /// [again] = Resend: pehle bheja hua number hi
  Future<void> sendOtp([String? again]) async {
    final p = again ?? OtpApi.phoneForServer(dialController.text, phoneController.text.trim());
    if (p == null) {
      showErrorSnackBar("Please enter a valid mobile number with country code");
      return;
    }
    setState(() => isSending = true);
    try {
      final res = await ref.read(otpApiProvider).phoneChangeSendOtp(p);
      if (res["status"] == true) {
        final data = otpData(res);
        otpController.clear();
        setState(() {
          phone10 = p;
          phoneMasked = (data["email_masked"] ?? data["phone_masked"])?.toString() ?? p;
          debugOtp = data["debug_otp"]?.toString();
          otpStep = true;
        });
        startTimer(otpInt(data["resend_after"], 30));
        showSuccessSnackBar(res["message"]?.toString() ?? "OTP sent");
      }
    } catch (e) {
      log(e.toString());
    } finally {
      if (mounted) setState(() => isSending = false);
    }
  }

  Future<void> verify() async {
    if (isVerifying) return;
    final otp = otpController.text.trim();
    if (otp.length != 6) {
      showErrorSnackBar("Please enter complete 6-digit OTP");
      return;
    }
    setState(() => isVerifying = true);
    try {
      final res = await ref.read(otpApiProvider).phoneChangeVerifyOtp(phone10, otp);
      if (res["status"] == true) {
        final newPhone = (otpData(res)["phone"] ?? phone10).toString();
        showSuccessSnackBar(res["message"]?.toString() ?? "Mobile number updated");
        if (mounted) Navigator.pop(context, newPhone);
      } else {
        otpController.clear();
      }
    } catch (e) {
      log(e.toString());
      otpController.clear();
    } finally {
      if (mounted) setState(() => isVerifying = false);
    }
  }

  PinTheme _pin(Color border, double width) => PinTheme(
        width: 46.w,
        height: 56.h,
        textStyle: GoogleFonts.outfit(
          color: const Color(0xff1B1E28),
          fontSize: 20.sp,
          fontWeight: FontWeight.w600,
        ),
        decoration: BoxDecoration(
          color: AppColors.scaffoldBg,
          borderRadius: BorderRadius.circular(6.r),
          border: Border.all(color: border, width: width),
        ),
      );

  TextStyle _label() => GoogleFonts.outfit(
        fontSize: 15.sp,
        fontWeight: FontWeight.w700,
        color: AppColors.heading,
        letterSpacing: -0.2,
      );

  @override
  Widget build(BuildContext context) {
    final busy = isSending || isVerifying;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scaffoldBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: const Color(0xff101C16), size: 22.sp),
          onPressed: busy ? null : () => Navigator.pop(context),
        ),
        title: Text(
          "Change Mobile Number",
          style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.w700, color: AppColors.heading),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Current Number", style: _label()),
              SizedBox(height: 6.h),
              Text(
                widget.currentPhone.isEmpty ? "-" : widget.currentPhone,
                style: GoogleFonts.outfit(fontSize: 17.sp, fontWeight: FontWeight.w500, color: const Color(0xff26332D)),
              ),
              SizedBox(height: 22.h),
              if (!otpStep) ...[
                Text("New Mobile Number", style: _label()),
                SizedBox(height: 7.h),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 78.w,
                      child: TextField(
                        controller: dialController,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [LengthLimitingTextInputFormatter(5)],
                        style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.w600, color: const Color(0xff101C16)),
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 14.h),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6.r),
                            borderSide: const BorderSide(color: Color.fromRGBO(16, 28, 22, 0.3)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6.r),
                            borderSide: BorderSide(color: AppColors.heading, width: 1.4),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                child: TextField(
                  controller: phoneController,
                  autofocus: true,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(14),
                  ],
                  style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.w500, color: const Color(0xff101C16)),
                  decoration: InputDecoration(
                    hintText: "Enter new mobile number",
                    hintStyle: GoogleFonts.outfit(fontSize: 16.sp, color: const Color.fromRGBO(0, 0, 0, 0.4)),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6.r),
                      borderSide: const BorderSide(color: Color.fromRGBO(16, 28, 22, 0.3)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6.r),
                      borderSide: BorderSide(color: AppColors.heading, width: 1.4),
                    ),
                  ),
                ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Text(
                  "Indian (+91) number: OTP comes on the new number. Outside India: OTP comes to your registered email.",
                  style: GoogleFonts.outfit(fontSize: 13.sp, color: const Color(0xff26332D)),
                ),
              ] else ...[
                Text("Enter OTP", style: _label()),
                SizedBox(height: 6.h),
                Text(
                  "Sent to $phoneMasked",
                  style: GoogleFonts.outfit(fontSize: 14.sp, color: const Color(0xff26332D)),
                ),
                if (debugOtp != null && debugOtp!.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    "Test mode OTP: $debugOtp",
                    style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFFAE8130)),
                  ),
                ],
                SizedBox(height: 16.h),
                Pinput(
                  controller: otpController,
                  length: 6,
                  autofocus: true,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  keyboardType: TextInputType.number,
                  onCompleted: (_) => verify(),
                  defaultPinTheme: _pin(const Color(0xff4F5752), 1.2.w),
                  focusedPinTheme: _pin(AppColors.heading, 1.5.w),
                  submittedPinTheme: _pin(AppColors.heading, 1.2.w),
                ),
                SizedBox(height: 14.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: busy ? null : () => setState(() => otpStep = false),
                      child: Text(
                        "Change number",
                        style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.w600, color: const Color(0xff101C16)),
                      ),
                    ),
                    seconds > 0
                        ? Text(
                            "Resend in 00:${seconds.toString().padLeft(2, '0')}",
                            style: GoogleFonts.outfit(fontSize: 14.sp, color: const Color(0xff999999)),
                          )
                        : GestureDetector(
                            onTap: isSending
                                ? null
                                : () => sendOtp(phone10), // wahi number dobara
                            child: Text(
                              isSending ? "Sending..." : "Resend OTP",
                              style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.w600, color: const Color(0xff101C16)),
                            ),
                          ),
                  ],
                ),
              ],
              SizedBox(height: 30.h),
              SizedBox(
                width: double.infinity,
                height: 52.h,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.heading,
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                  ),
                  onPressed: busy ? null : (otpStep ? verify : sendOtp),
                  child: busy
                      ? SizedBox(
                          width: 20.w,
                          height: 20.h,
                          child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          otpStep ? "Verify & Update" : "Send OTP",
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 16.sp, color: Colors.white),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
