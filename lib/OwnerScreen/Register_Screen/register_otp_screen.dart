import 'dart:async';
import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import 'package:property_care/core/AuthService/OtpApi.dart';
import 'package:property_care/core/Utils/showMessage.dart';
import 'package:property_care/core/constant/appColor.dart';

/// Register se pehle mobile number OTP verify (2 Dec 2026).
/// OTP sahi -> phone_verify_token -> onVerified(token) (Register screen account banata hai).
/// onVerified false lautaye (jaise email pehle se hai) to user isi screen par rehta hai,
/// token yaad rehta hai - dobara OTP nahi maangna padta.
class RegisterOtpScreen extends ConsumerStatefulWidget {
  final String phone; // 10 digit
  final String phoneMasked;
  final int resendAfter;
  final String? debugOtp; // sirf staging (SMS_DRIVER=log)
  final Future<bool> Function(String token) onVerified;

  const RegisterOtpScreen({
    super.key,
    required this.phone,
    required this.phoneMasked,
    required this.onVerified,
    this.resendAfter = 30,
    this.debugOtp,
  });

  @override
  ConsumerState<RegisterOtpScreen> createState() => _RegisterOtpScreenState();
}

class _RegisterOtpScreenState extends ConsumerState<RegisterOtpScreen> {
  final TextEditingController otpController = TextEditingController();
  bool isLoading = false;
  bool isResending = false;
  String? verifiedToken;
  String? debugOtp;
  Timer? timer;
  int seconds = 30;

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

  @override
  void initState() {
    super.initState();
    debugOtp = widget.debugOtp;
    WidgetsBinding.instance.addPostFrameCallback((_) => startTimer(widget.resendAfter));
  }

  @override
  void dispose() {
    timer?.cancel();
    otpController.dispose();
    super.dispose();
  }

  Future<void> verify() async {
    if (isLoading) return;
    final otp = otpController.text.trim();

    // OTP pehle hi verify ho chuka (register fail hua tha) -> seedha account banao
    if (verifiedToken == null && otp.length != 6) {
      showErrorSnackBar("Please enter complete 6-digit OTP");
      return;
    }

    setState(() => isLoading = true);
    try {
      if (verifiedToken == null) {
        final res = await ref.read(otpApiProvider).registerVerifyOtp(widget.phone, otp);
        if (res["status"] != true) {
          otpController.clear();
          return;
        }
        verifiedToken = (otpData(res)["phone_verify_token"] ?? "").toString();
        if (verifiedToken!.isEmpty) {
          verifiedToken = null;
          showErrorSnackBar("Verification failed. Please try again.");
          return;
        }
      }
      await widget.onVerified(verifiedToken!);
    } catch (e) {
      log(e.toString());
      if (verifiedToken == null) otpController.clear();
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> resend() async {
    setState(() => isResending = true);
    try {
      final res = await ref.read(otpApiProvider).registerSendOtp(widget.phone);
      if (res["status"] == true) {
        final data = otpData(res);
        otpController.clear();
        setState(() {
          verifiedToken = null;
          debugOtp = data["debug_otp"]?.toString();
        });
        startTimer(otpInt(data["resend_after"], 30));
        showSuccessSnackBar(res["message"]?.toString() ?? "OTP sent");
      }
    } catch (e) {
      log(e.toString());
    } finally {
      if (mounted) setState(() => isResending = false);
    }
  }

  PinTheme _pin(Color border, double width) => PinTheme(
        width: 48.w,
        height: 59.h,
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

  @override
  Widget build(BuildContext context) {
    final verified = verifiedToken != null;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SingleChildScrollView(
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: 180.h,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Image.asset("assets/verify_otp.png", width: 177.w, fit: BoxFit.contain),
                  ),
                  Positioned(
                    top: 50.h,
                    left: 20.w,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        height: 44.h,
                        width: 44.w,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6.r),
                          border: Border.all(color: const Color.fromRGBO(16, 28, 22, 0.3)),
                        ),
                        child: Center(
                          child: Icon(Icons.arrow_back, color: const Color(0xff101C16), size: 20.sp),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 19.h),
            Text(
              "VERIFY YOUR NUMBER",
              style: GoogleFonts.outfit(
                fontSize: 22.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
                letterSpacing: -0.39,
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              "We've sent a 6-digit verification code to",
              style: GoogleFonts.outfit(
                fontSize: 15.sp,
                fontWeight: FontWeight.w500,
                color: const Color(0xff26332D),
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              widget.phoneMasked,
              style: GoogleFonts.outfit(
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
              ),
            ),
            if (debugOtp != null && debugOtp!.isNotEmpty) ...[
              SizedBox(height: 6.h),
              Text(
                "Test mode OTP: $debugOtp",
                style: GoogleFonts.outfit(fontSize: 13.sp, color: AppColors.accentGold, fontWeight: FontWeight.w600),
              ),
            ],
            SizedBox(height: 28.h),
            if (verified)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.verified, color: AppColors.green, size: 20.sp),
                    SizedBox(width: 6.w),
                    Text(
                      "Mobile number verified",
                      style: GoogleFonts.outfit(fontSize: 15.sp, fontWeight: FontWeight.w600, color: AppColors.green),
                    ),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 40.w),
                child: Pinput(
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
              ),
              SizedBox(height: 18.h),
              if (seconds > 0)
                Text(
                  "Resend code in 00:${seconds.toString().padLeft(2, '0')}",
                  style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.w500, color: const Color(0xff101C16)),
                )
              else
                GestureDetector(
                  onTap: isResending ? null : resend,
                  child: Text(
                    isResending ? "Sending OTP..." : "Didn't receive the code? Resend OTP",
                    style: GoogleFonts.outfit(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                      color: isResending ? const Color(0xff999999) : const Color(0xff101C16),
                    ),
                  ),
                ),
            ],
            SizedBox(height: 36.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: SizedBox(
                height: 52.h,
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.heading,
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                  ),
                  onPressed: isLoading ? null : verify,
                  child: isLoading
                      ? SizedBox(
                          width: 20.w,
                          height: 20.h,
                          child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          verified ? "Create Account" : "Verify & Create Account",
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w700,
                            fontSize: 16.sp,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                        ),
                ),
              ),
            ),
            SizedBox(height: 14.h),
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(context),
              child: Text(
                "Change number / details",
                style: GoogleFonts.outfit(fontSize: 14.sp, fontWeight: FontWeight.w600, color: const Color(0xff101C16)),
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }
}
