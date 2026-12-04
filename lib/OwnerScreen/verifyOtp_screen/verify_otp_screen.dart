import 'dart:async';
import 'dart:developer';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pinput/pinput.dart';
import 'package:property_care/OwnerScreen/verifyOtp_screen/resetPasswordScreen.dart';
import 'package:property_care/core/constant/appColor.dart';

import '../../core/AuthService/OtpApi.dart';
import '../../core/Utils/showMessage.dart';

class VerifyOtpScreen extends ConsumerStatefulWidget {
  /// Naam purana hai, ab isme 10 digit mobile number aata hai (forgot password sirf number se)
  final String email;
  final String? phoneMasked;
  final int resendAfter;
  final String? debugOtp; // sirf staging (SMS_DRIVER=log)
  const VerifyOtpScreen({
    super.key,
    required this.email,
    this.phoneMasked,
    this.resendAfter = 30,
    this.debugOtp,
  });

  @override
  ConsumerState<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends ConsumerState<VerifyOtpScreen> {
  bool isLoading = false;
  bool isResending = false;
  String otp = "";
  Timer? timer;
  int seconds = 30;
  String? debugOtp;
  final TextEditingController otpController = TextEditingController();

  String getMaskedContact() {
    if (widget.phoneMasked != null && widget.phoneMasked!.isNotEmpty) {
      return widget.phoneMasked!;
    }
    final contact = widget.email.trim();
    final isPhone = RegExp(r'^\+?[0-9]+$').hasMatch(contact);
    if (isPhone && contact.length >= 4) {
      String firstTwo = contact.substring(0, 2);
      String lastTwo = contact.substring(contact.length - 2);
      String mask = List.generate(contact.length - 4, (index) => 'X').join('');
      return "$firstTwo$mask$lastTwo";
    }
    return contact;
  }

  void startTimer([int from = 30]) {
    timer?.cancel();

    setState(() {
      seconds = from;
    });

    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (seconds > 0) {
        setState(() {
          seconds--;
        });
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    debugOtp = widget.debugOtp;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => startTimer(widget.resendAfter),
    );
  }

  @override
  void dispose() {
    timer?.cancel();
    otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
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
                    child: Image.asset(
                      "assets/verify_otp.png",
                      width: 146.w,
                      fit: BoxFit.contain,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Image.asset(
                      "assets/verify_otp.png",
                      width: 177.w,
                      fit: BoxFit.contain,
                    ),
                  ),
                  Positioned(
                    top: 50.h,
                    left: 20.w,
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(context);
                      },
                      child: Container(
                        height: 44.h,
                        width: 44.w,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6.r),
                          border: Border.all(
                            color: const Color.fromRGBO(16, 28, 22, 0.3),
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.arrow_back,
                            color: const Color(0xff101C16),
                            size: 20.sp,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 19.h),
            Container(
              height: 90.h,
              width: 90.w,
              decoration: BoxDecoration(
                color: const Color.fromRGBO(16, 28, 22, 0.15),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Center(
                child: Image.asset(
                  "assets/Vector.png",
                  height: 44.h,
                  width: 38.w,
                ),
              ),
            ),
            SizedBox(height: 16.h),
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
                letterSpacing: -0.2,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              getMaskedContact(),
              style: GoogleFonts.outfit(
                fontSize: 17.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.heading,
                letterSpacing: -0.2,
              ),
            ),
            if (debugOtp != null && debugOtp!.isNotEmpty) ...[
              SizedBox(height: 6.h),
              Text(
                "Test mode OTP: $debugOtp",
                style: GoogleFonts.outfit(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accentGold,
                ),
              ),
            ],
            SizedBox(height: 28.h),
            Text(
              "ENTER OTP",
              style: GoogleFonts.outfit(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.heading,
                letterSpacing: -0.2,
              ),
            ),
            SizedBox(height: 14.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 40.w),
              child: Pinput(
                controller: otpController,
                length: 6,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                keyboardType: TextInputType.number,
                onCompleted: (value) {
                  otp = value;
                  // otp entered
                },
                defaultPinTheme: PinTheme(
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
                    border: Border.all(
                      color: const Color(0xff4F5752),
                      width: 1.2.w,
                    ),
                  ),
                ),
                focusedPinTheme: PinTheme(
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
                    border: Border.all(color: AppColors.heading, width: 1.5.w),
                  ),
                ),
                submittedPinTheme: PinTheme(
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
                    border: Border.all(color: AppColors.heading, width: 1.2.w),
                  ),
                ),
              ),
            ),
            SizedBox(height: 18.h),
            Text(
              "Resend code in 00:${seconds.toString().padLeft(2, '0')}",
              style: GoogleFonts.outfit(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: const Color(0xff101C16),
              ),
            ),
            SizedBox(height: 14.h),
            GestureDetector(
              onTap: seconds == 0 && !isResending
                  ? () async {
                      try {
                        setState(() {
                          isResending = true;
                        });
                        final res = await ref
                            .read(otpApiProvider)
                            .forgotSendOtp(widget.email);
                        if (res["status"] == true) {
                          final data = otpData(res);
                          otp = "";
                          otpController.clear();
                          setState(() {
                            debugOtp = data["debug_otp"]?.toString();
                          });
                          startTimer(otpInt(data["resend_after"], 30));
                          showSuccessSnackBar("Resend OTP Successful");
                        }
                      } catch (e) {
                        log(e.toString());
                      } finally {
                        if (mounted) {
                          setState(() {
                            isResending = false;
                          });
                        }
                      }
                    }
                  : null,
              child: Text(
                isResending
                    ? "Sending OTP..."
                    : "Didn't receive the code? Resend OTP",
                style: GoogleFonts.outfit(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  color: seconds == 0 && !isResending
                      ? const Color(0xff101C16)
                      : const Color(0xff999999),
                ),
              ),
            ),
            SizedBox(height: 36.h),
            Padding(
              padding: EdgeInsets.only(left: 20.w, right: 20.w),
              child: SizedBox(
                height: 52.h,
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.heading,
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  onPressed: isLoading
                      ? null
                      : () async {
                          otp = otpController.text.trim();
                          if (otp.length != 6) {
                            showErrorSnackBar(
                              "Please enter complete 6-digit OTP",
                            );
                            return;
                          }
                          try {
                            setState(() {
                              isLoading = true;
                            });
                            final res = await ref
                                .read(otpApiProvider)
                                .forgotVerifyOtp(widget.email, otp);
                            final data = otpData(res);
                            final token = (data["reset_token"] ?? "")
                                .toString();
                            if (res["status"] == true && token.isNotEmpty) {
                              final accounts = (data["accounts"] is List)
                                  ? (data["accounts"] as List)
                                        .whereType<Map>()
                                        .map(
                                          (e) => Map<String, dynamic>.from(e),
                                        )
                                        .toList()
                                  : <Map<String, dynamic>>[];
                              if (context.mounted) {
                                Navigator.pushReplacement(
                                  context,
                                  CupertinoPageRoute(
                                    builder: (context) => ResetPasswordScreen(
                                      email: widget.email,
                                      resetToken: token,
                                      accounts: accounts,
                                    ),
                                  ),
                                );
                              }
                            } else {
                              setState(() {
                                otp = "";
                                otpController.clear();
                              });
                            }
                          } catch (e) {
                            log(e.toString());
                            setState(() {
                              otp = "";
                              otpController.clear();
                            });
                          } finally {
                            if (mounted) {
                              setState(() {
                                isLoading = false;
                              });
                            }
                          }
                        },
                  child: isLoading
                      ? Center(
                          child: SizedBox(
                            width: 20.w,
                            height: 20.h,
                            child: const CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          ),
                        )
                      : Text(
                          "Verify",
                          style: GoogleFonts.outfit(
                            fontWeight: FontWeight.w700,
                            fontSize: 16.sp,
                            color: const Color(0xffFFFFFF),
                            letterSpacing: 0.2,
                          ),
                        ),
                ),
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }
}
