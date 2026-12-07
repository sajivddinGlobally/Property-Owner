// To parse this JSON data, do
//
//     final registerBodyModel = registerBodyModelFromJson(jsonString);

import 'dart:convert';

RegisterBodyModel registerBodyModelFromJson(String str) =>
    RegisterBodyModel.fromJson(json.decode(str));

String registerBodyModelToJson(RegisterBodyModel data) =>
    json.encode(data.toJson());

class RegisterBodyModel {
  String? name;
  String? email;
  String? phone;
  String? password;
  String? role;
  String? confirmPassword;
  String? propertyNameNumber;
  // Mobile OTP verify ke baad mila token (2 Dec 2026). Null ho to key nahi jaati.
  String? phoneVerifyToken;
  // Email OTP verify ke baad mila token (5 Dec 2026). Null ho to key nahi jaati.
  String? emailVerifyToken;

  RegisterBodyModel({
    this.name,
    this.email,
    this.phone,
    this.password,
    this.role,
    this.confirmPassword,
    this.propertyNameNumber,
    this.phoneVerifyToken,
    this.emailVerifyToken,
  });

  factory RegisterBodyModel.fromJson(Map<String, dynamic> json) =>
      RegisterBodyModel(
        name: json["name"],
        email: json["email"],
        phone: json["phone"],
        password: json["password"],
        role: json["role"],
        confirmPassword: json["confirm_password"],
        propertyNameNumber: json["property_name_number"],
        phoneVerifyToken: json["phone_verify_token"],
        emailVerifyToken: json["email_verify_token"],
      );

  Map<String, dynamic> toJson() => {
    "name": name,
    "email": email,
    "phone": phone,
    "password": password,
    "role": role,
    "confirm_password": confirmPassword,
    "property_name_number": propertyNameNumber,
    if (phoneVerifyToken != null) "phone_verify_token": phoneVerifyToken,
    if (emailVerifyToken != null) "email_verify_token": emailVerifyToken,
  };
}
