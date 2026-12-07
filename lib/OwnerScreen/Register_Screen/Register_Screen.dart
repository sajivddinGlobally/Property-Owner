import 'dart:developer';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:property_care/OwnerScreen/login_screen.dart';
import 'package:property_care/core/Utils/showMessage.dart';
import 'package:property_care/core/constant/appColor.dart';
import 'package:intl_phone_field/country_picker_dialog.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:dio/dio.dart';
import '../../core/AuthService/AuthServiceProvider.dart';
import '../../core/AuthService/OtpApi.dart';
import '../../core/widgets/register_phone_otp.dart';
import 'PrivacyPolicyScreen.dart';
import 'TermsAndConditionsScreen.dart';
import 'provider/availableFlatsProvider.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  bool isPasswordVisible = false;
  bool isConfirmPasswordVisible = false;
  bool associationAgreeTerms = false;
  bool ownerAgreeTerms = false;
  bool isOwnerPasswordVisible = false;
  bool isOwnerConfirmPasswordVisible = false;
  bool isLoading = false;
  String? selectedFlatNameNumber;

  // OTP form ke andar (5 Dec 2026): India (+91) = Mobile + Email dono, bahar ka number = sirf Email.
  // Verify ke baad ke token (register fail ho to dobara OTP na maange)
  String? _verifyToken;
  String? _verifiedPhone;
  String? _emailToken;
  String? _verifiedEmail;
  String _dialCode = "91"; // IntlPhoneField ka country code

  bool get _isIndia => OtpApi.isIndiaCode(_dialCode);

  // Inline OTP boxes - reset ke liye
  final GlobalKey<RegisterPhoneOtpState> _otpKey =
      GlobalKey<RegisterPhoneOtpState>();
  final GlobalKey<RegisterPhoneOtpState> _emailOtpKey =
      GlobalKey<RegisterPhoneOtpState>();

  bool _phoneVerifiedNow() {
    if (!_isIndia) return true;
    final p = OtpApi.normalizePhone(mobileController.text.trim());
    return p != null && _verifyToken != null && _verifiedPhone == p;
  }

  bool _emailVerifiedNow() {
    final e = OtpApi.normalizeEmail(emailController.text);
    return e != null && _emailToken != null && _verifiedEmail == e;
  }

  /// Account banao. true = account bana (Login par bhej diya).
  Future<bool> _register(String phoneForServer) async {
    try {
      final service = ref.read(authServiceProvider);
      final response = await service.register(
        name: nameController.text.trim(),
        email: emailController.text.trim(),
        phone: phoneForServer,
        password: passwordController.text.trim(),
        confirmPassword: confirmPasswordController.text.trim(),
        propertyNameNumber: "",
        role: 'property_owner',
        phoneVerifyToken: _isIndia ? _verifyToken : null,
        emailVerifyToken: _emailToken,
      );
      if (response.status == true) {
        _verifyToken = null;
        _verifiedPhone = null;
        _emailToken = null;
        _verifiedEmail = null;
        showSuccessSnackBar(response.message ?? "Account created successfully");
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            CupertinoPageRoute(builder: (context) => LoginScreen()),
            (route) => false,
          );
        }
        return true;
      }
    } catch (e) {
      log(e.toString());
      // Token expire / match nahi -> us field par dobara "Verify"
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map && data["otp_required"] == true) {
          _verifyToken = null;
          _verifiedPhone = null;
          _otpKey.currentState?.reset();
        }
        if (data is Map && data["email_otp_required"] == true) {
          _emailToken = null;
          _verifiedEmail = null;
          _emailOtpKey.currentState?.reset();
        }
        if (mounted) setState(() {});
      }
    }
    return false;
  }

  /// CREATE ACCOUNT: form + terms + verified (India: mobile + email, bahar: email) -> account
  Future<void> _createAccount({bool fromVerify = false}) async {
    if (isLoading) return;
    if (!_formKey.currentState!.validate()) {
      if (fromVerify) {
        showSuccessSnackBar("Verified. Please complete the form and tap Create Account.");
      }
      return;
    }
    if (ownerAgreeTerms == false) {
      if (fromVerify) {
        showSuccessSnackBar("Verified. Please accept the terms and tap Create Account.");
      } else {
        showErrorSnackBar("Please agree to the terms and conditions");
      }
      return;
    }
    final phoneForServer = OtpApi.phoneForServer(_dialCode, mobileController.text.trim());
    if (phoneForServer == null) {
      showErrorSnackBar("Please enter a valid mobile number");
      return;
    }
    if (!_phoneVerifiedNow()) {
      showErrorSnackBar("Please verify your mobile number first (tap Verify)");
      return;
    }
    if (!_emailVerifiedNow()) {
      showErrorSnackBar("Please verify your email first (tap Verify)");
      return;
    }
    setState(() => isLoading = true);
    try {
      await _register(phoneForServer);
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  /// Ek verify hua: baaki bhi verified + form bhara -> account bana do
  void _afterVerify(String what) {
    if (!_phoneVerifiedNow() || !_emailVerifiedNow()) {
      final pending = !_emailVerifiedNow() ? "email" : "mobile number";
      showSuccessSnackBar("$what verified. Please verify your $pending too.");
      return;
    }
    if (_formFilled()) {
      _createAccount(fromVerify: true);
    } else {
      showSuccessSnackBar("$what verified. Please complete the form and tap Create Account.");
    }
  }

  /// Baaki form bhara hai to verify hote hi account bana do
  bool _formFilled() =>
      nameController.text.trim().isNotEmpty &&
      emailController.text.trim().isNotEmpty &&
      passwordController.text.isNotEmpty &&
      confirmPasswordController.text.isNotEmpty &&
      ownerAgreeTerms;

  final TextEditingController nameController = TextEditingController();
  final TextEditingController mobileController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController associationController = TextEditingController();
  final TextEditingController locationController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
      TextEditingController();
  final TextEditingController apartmentController = TextEditingController();

  @override
  void dispose() {
    nameController.dispose();
    mobileController.dispose();
    emailController.dispose();
    associationController.dispose();
    locationController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final getAvailableFlatState = ref.watch(getAvailableFlatsProvider);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                height: 170.h,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Image.asset(
                        "assets/circuler_img.png",
                        width: 146.w,
                        fit: BoxFit.contain,
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Image.asset(
                        "assets/circuler_img.png",
                        width: 177.w,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                ),
              ),
              Center(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    ClipOval(
                      child: Image.asset(
                        // "assets/property_img.png",
                        "assets/new_logo.jpeg",
                        width: 100.w,
                        height: 100.w,
                        fit: BoxFit.cover,
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      "Create Account",
                      style: GoogleFonts.uoqMunThenKhung(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF000000),
                        letterSpacing: 1,
                      ),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      textAlign: TextAlign.center,
                      "REGISTER TO MANAGE YOUR PROPERTY",
                      style: GoogleFonts.outfit(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF000000),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.w),
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20.w),
                padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 13.h),
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Color(0xFF000000), width: 1.w),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "ACCOUNT INFORMATION",
                      style: GoogleFonts.outfit(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF000000),
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 16.w),
                    fieldLabel("FULL NAME"),
                    customTextField(
                      controller: nameController,
                      hintText: "Enter Your Full Name",
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Please enter your full name";
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 13.w),
                    fieldLabel("EMAIL ADDRESS"),
                    // Email ke aage Verify -> OTP email par -> Verified (5 Dec 2026)
                    RegisterPhoneOtp(
                      key: _emailOtpKey,
                      isEmail: true,
                      phoneController: emailController,
                      phoneField: customTextField(
                        controller: emailController,
                        hintText: "Enter Your Email Address",
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return "Please enter your email address";
                          }
                          if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(value)) {
                            return "Please enter a valid email address";
                          }
                          return null;
                        },
                      ),
                      onVerified: (token, email) {
                        setState(() {
                          _emailToken = token;
                          _verifiedEmail = email;
                        });
                        _afterVerify("Email");
                      },
                      onUnverified: () => setState(() {
                        _emailToken = null;
                        _verifiedEmail = null;
                      }),
                    ),
                    SizedBox(height: 13.w),
                    fieldLabel("MOBILE NUMBER"),
                    // Mobile OTP form ke andar hi: Verify -> OTP -> Verified (5 Dec 2026)
                    // Mobile OTP sirf India (+91). Bahar ka number = sirf email verify
                    RegisterPhoneOtp(
                      key: _otpKey,
                      hidden: !_isIndia,
                      hiddenNote:
                          "Mobile OTP is only for Indian (+91) numbers. For other countries, your email will be verified.",
                      phoneController: mobileController,
                      phoneField: customPhoneField(
                        controller: mobileController,
                        hintText: "Enter Your Mobile Number",
                        onCountryChanged: (dial) {
                          if (dial != _dialCode) {
                            setState(() => _dialCode = dial);
                          }
                        },
                      ),
                      onVerified: (token, phone10) {
                        setState(() {
                          _verifyToken = token;
                          _verifiedPhone = phone10;
                        });
                        _afterVerify("Mobile number");
                      },
                      onUnverified: () => setState(() {
                        _verifyToken = null;
                        _verifiedPhone = null;
                      }),
                    ),
                    SizedBox(height: 13.w),
                    fieldLabel("PASSWORD"),
                    customTextField(
                      controller: passwordController,
                      hintText: "Create a strong password",
                      obscureText: !isOwnerPasswordVisible,
                      showVisibilityIcon: true,
                      onVisibilityTap: () {
                        setState(() {
                          isOwnerPasswordVisible = !isOwnerPasswordVisible;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Please enter your password";
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 13.h),
                    fieldLabel("CONFIRM PASSWORD"),
                    customTextField(
                      controller: confirmPasswordController,
                      hintText: "Re-enter your password",
                      obscureText: !isOwnerConfirmPasswordVisible,
                      showVisibilityIcon: true,
                      onVisibilityTap: () {
                        setState(() {
                          isOwnerConfirmPasswordVisible =
                              !isOwnerConfirmPasswordVisible;
                        });
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return "Please enter your confirm password";
                        }
                        if (value != passwordController.text) {
                          return "Passwords do not match";
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 30.h),
                    // Text(
                    //   "PROPERTY INFORMATION",
                    //   style: GoogleFonts.outfit(
                    //     fontSize: 18.sp,
                    //     fontWeight: FontWeight.w500,
                    //     color: Color(0xFF000000),
                    //     letterSpacing: -0.3,
                    //   ),
                    // ),
                    // SizedBox(height: 10.w),
                    // fieldLabel("Apartment / Flat Number (Optional)"),
                    // getAvailableFlatState.when(
                    //   data: (data) {
                    //     return DropdownButtonFormField<String>(
                    //       isExpanded: true,
                    //       value: selectedFlatNameNumber,
                    //       // validator: (value) {
                    //       //   if (value == null || value.isEmpty) {
                    //       //     return "Please select an apartment / flat";
                    //       //   }
                    //       //   return null;
                    //       // },
                    //       icon: Icon(
                    //         Icons.keyboard_arrow_down,
                    //         color: const Color(0xFF000000),
                    //         size: 20.sp,
                    //       ),
                    //       style: GoogleFonts.outfit(
                    //         fontSize: 17.sp,
                    //         color: const Color(0xff101C16),
                    //       ),
                    //       autovalidateMode: AutovalidateMode.onUserInteraction,
                    //       decoration: InputDecoration(
                    //         isDense: true,
                    //         hintText: 'Select Flat',
                    //         hintStyle: GoogleFonts.outfit(
                    //           fontSize: 15.sp,
                    //           fontWeight: FontWeight.w500,
                    //           color: const Color.fromRGBO(0, 0, 0, 0.6),
                    //           letterSpacing: -0.3,
                    //         ),
                    //         contentPadding: EdgeInsets.symmetric(
                    //           horizontal: 10.w,
                    //           vertical: 10.h,
                    //         ),
                    //         enabledBorder: OutlineInputBorder(
                    //           borderRadius: BorderRadius.circular(6.r),
                    //           borderSide: BorderSide(
                    //             color: const Color(0xFF000000),
                    //             width: 1.w,
                    //           ),
                    //         ),
                    //         focusedBorder: OutlineInputBorder(
                    //           borderRadius: BorderRadius.circular(6.r),
                    //           borderSide: BorderSide(
                    //             color: const Color(0xFF000000),
                    //             width: 1.w,
                    //           ),
                    //         ),
                    //         border: OutlineInputBorder(
                    //           borderRadius: BorderRadius.circular(6.r),
                    //           borderSide: BorderSide(
                    //             color: const Color(0xFF000000),
                    //             width: 1.w,
                    //           ),
                    //         ),
                    //         errorBorder: OutlineInputBorder(
                    //           borderRadius: BorderRadius.circular(6.r),
                    //           borderSide: BorderSide(
                    //             color: const Color(0xFF000000),
                    //             width: 1.w,
                    //           ),
                    //         ),
                    //         focusedErrorBorder: OutlineInputBorder(
                    //           borderRadius: BorderRadius.circular(6.r),
                    //           borderSide: BorderSide(
                    //             color: const Color(0xFF000000),
                    //             width: 1.w,
                    //           ),
                    //         ),
                    //       ),
                    //       items: data.data?.map((flat) {
                    //         return DropdownMenuItem<String>(
                    //           value: flat.propertyNameNumber.toString(),
                    //           child: Text(
                    //             // "${flat.propertyNameNumber ?? ''} (${flat.complex?.name ?? ''})",
                    //             flat.complex?.name != null
                    //                 ? "${flat.propertyNameNumber ?? ''} (${flat.complex!.name})"
                    //                 : "${flat.propertyNameNumber ?? ''}",
                    //             maxLines: 1,
                    //             overflow: TextOverflow.ellipsis,
                    //             style: GoogleFonts.outfit(
                    //               fontSize: 18.sp,
                    //               fontWeight: FontWeight.w500,
                    //               color: AppColors.heading,
                    //               letterSpacing: -0.2,
                    //             ),
                    //           ),
                    //         );
                    //       }).toList(),
                    //       onChanged: (value) {
                    //         setState(() {
                    //           selectedFlatNameNumber = value;
                    //         });
                    //       },
                    //     );
                    //   },
                    //   error: (e, s) {
                    //     log("error $e");
                    //     return Center(child: Text("Something went wrong"));
                    //   },
                    //   loading: () {
                    //     return Center(
                    //       child: CircularProgressIndicator(
                    //         color: AppColors.heading,
                    //       ),
                    //     );
                    //   },
                    // ),
                    // SizedBox(height: 20.w),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 25.w,
                          height: 25.w,
                          color: Colors.white,
                          child: Checkbox(
                            value: ownerAgreeTerms,
                            onChanged: (value) {
                              setState(() {
                                ownerAgreeTerms = value ?? false;
                              });
                            },
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            side: const BorderSide(
                              color: Color(0xFF000000),
                              width: 1,
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: GoogleFonts.outfit(
                                fontSize: 14.sp,
                                color: const Color(0xFF101C16),
                                fontWeight: FontWeight.w500,
                                letterSpacing: -0.2,
                              ),
                              children: [
                                const TextSpan(text: "I agree to the "),
                                TextSpan(
                                  text: "Terms & Conditions",
                                  style: GoogleFonts.outfit(
                                    fontSize: 14.sp,
                                    color: const Color(0xFFD4A017),
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const TermsAndConditionsScreen(),
                                        ),
                                      );
                                    },
                                ),
                                const TextSpan(text: " and "),
                                TextSpan(
                                  text: "Privacy Policy",
                                  style: GoogleFonts.outfit(
                                    fontSize: 14.sp,
                                    color: const Color(0xFFD4A017),
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const PrivacyPolicyScreen(),
                                        ),
                                      );
                                    },
                                ),
                                const TextSpan(text: "."),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.w),
                    SizedBox(
                      width: double.infinity,
                      height: 40.h,
                      child: ElevatedButton(
                        onPressed: isLoading ? null : () => _createAccount(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF101C16),
                          elevation: 0,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                        child: isLoading
                            ? Center(
                                child: SizedBox(
                                  width: 20.w,
                                  height: 20.h,
                                  child: CircularProgressIndicator(
                                    color: AppColors.heading,
                                    strokeWidth: 1.5,
                                  ),
                                ),
                              )
                            : Text(
                                "CREATE ACCOUNT",
                                style: GoogleFonts.outfit(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                  letterSpacing: 0.1,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.h),
              Center(
                child: InkWell(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: "Already have an account?  ",
                          style: GoogleFonts.outfit(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF000000),
                          ),
                        ),
                        TextSpan(
                          text: "Login",
                          style: GoogleFonts.outfit(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF000000),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget sectionHeader({required String number, required String title}) {
    return Row(
      children: [
        Container(
          width: 28.w,
          height: 28.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF000000), width: 1.w),
            borderRadius: BorderRadius.circular(3.r),
          ),
          child: Text(
            number,
            style: GoogleFonts.outfit(
              fontSize: 15.sp,
              fontWeight: FontWeight.w500,
              color: Color(0xFF000000),
              letterSpacing: -0.3,
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
            color: Color(0xFF000000),
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  Widget fieldLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Text(
        text,
        style: GoogleFonts.outfit(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: Color(0xFF000000),
          letterSpacing: -0.3,
        ),
      ),
    );
  }

  Widget customPhoneField({
    required TextEditingController controller,
    required String hintText,
    ValueChanged<String>? onCountryChanged,
  }) {
    return IntlPhoneField(
      controller: controller,
      initialCountryCode: 'IN',
      onCountryChanged: (country) => onCountryChanged?.call(country.dialCode),
      cursorColor: const Color(0xff101C16),
      textAlignVertical: TextAlignVertical.center,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.outfit(
        fontSize: 18.sp,
        color: const Color(0xff101C16),
        letterSpacing: -0.2,
      ),
      dropdownTextStyle: GoogleFonts.outfit(
        fontSize: 16.sp,
        fontWeight: FontWeight.w500,
        color: const Color(0xff101C16),
        letterSpacing: -0.2,
      ),
      dropdownIconPosition: IconPosition.trailing,
      dropdownIcon: Icon(
        Icons.arrow_drop_down,
        color: const Color(0xff101C16),
        size: 20.sp,
      ),
      flagsButtonMargin: EdgeInsets.only(left: 4.w, right: 6.w),
      flagsButtonPadding: EdgeInsets.zero,
      showCountryFlag: true,
      invalidNumberMessage: "Please enter a valid 10-digit mobile number",
      validator: (phone) {
        if (phone == null || phone.number.trim().isEmpty) {
          return "Please enter your mobile number";
        }
        // India: 10 digit. Bahar: country ke hisaab se (6-14 digit)
        final isIndia = OtpApi.isIndiaCode(phone.countryCode);
        if (isIndia && !RegExp(r'^[0-9]{10}$').hasMatch(phone.number.trim())) {
          return "Please enter a valid 10-digit mobile number";
        }
        if (!isIndia && !RegExp(r'^[0-9]{6,14}$').hasMatch(phone.number.trim())) {
          return "Please enter a valid mobile number";
        }
        return null;
      },
      pickerDialogStyle: PickerDialogStyle(
        backgroundColor: Colors.white,
        countryCodeStyle: GoogleFonts.outfit(
          fontSize: 16.sp,
          fontWeight: FontWeight.w600,
          color: const Color(0xff101C16),
        ),
        countryNameStyle: GoogleFonts.outfit(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: const Color(0xff101C16),
        ),
        searchFieldCursorColor: const Color(0xff101C16),
        searchFieldInputDecoration: InputDecoration(
          hintText: "Search country",
          hintStyle: GoogleFonts.outfit(
            fontSize: 15.sp,
            color: const Color.fromRGBO(0, 0, 0, 0.5),
          ),
          prefixIcon: const Icon(Icons.search, color: Color(0xff101C16)),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12.w,
            vertical: 10.h,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6.r),
            borderSide: BorderSide(color: const Color(0xFF000000), width: 1.w),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6.r),
            borderSide: BorderSide(color: const Color(0xFF000000), width: 1.w),
          ),
        ),
      ),
      decoration: InputDecoration(
        isDense: true,
        counter: const SizedBox.shrink(),
        hintText: hintText,
        hintStyle: GoogleFonts.outfit(
          fontSize: 15.sp,
          fontWeight: FontWeight.w500,
          color: const Color.fromRGBO(0, 0, 0, 0.6),
          letterSpacing: -0.3,
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: const Color(0xFF000000), width: 1.w),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: const Color(0xFF000000), width: 1.w),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: Colors.red, width: 1.w),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: Colors.red, width: 1.w),
        ),
      ),
    );
  }

  Widget customTextField({
    required TextEditingController controller,
    required String hintText,
    TextInputType? keyboardType,
    bool obscureText = false,
    VoidCallback? onVisibilityTap,
    bool showVisibilityIcon = false,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      style: GoogleFonts.outfit(
        fontSize: 18.sp,
        color: const Color(0xff101C16),
        letterSpacing: -0.2,
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: hintText,
        hintStyle: GoogleFonts.outfit(
          fontSize: 15.sp,
          fontWeight: FontWeight.w500,
          color: Color.fromRGBO(0, 0, 0, 0.6),
          letterSpacing: -0.3,
        ),
        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
        suffixIcon: showVisibilityIcon
            ? InkWell(
                onTap: onVisibilityTap,
                child: Icon(
                  obscureText
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18.sp,
                  color: const Color(0xFF000000),
                ),
              )
            : null,
        // ⭐ IMPORTANT
        suffixIconConstraints: BoxConstraints(
          minHeight: 52.h,
          maxHeight: 52.h,
          minWidth: 46.w,
          maxWidth: 46.w,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: Color(0xFF000000), width: 1.w),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: Color(0xFF000000), width: 1.w),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: Colors.red, width: 1.w),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6.r),
          borderSide: BorderSide(color: Colors.red, width: 1.w),
        ),
      ),
    );
  }
}
