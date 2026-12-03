import 'dart:developer';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:hive/hive.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';
import 'package:property_care/OwnerScreen/login_screen.dart';
import 'package:property_care/core/Utils/key.dart';
import 'package:property_care/core/Utils/showMessage.dart';

bool _isRedirectingToLogin = false;

/// 403 + account inactive (backend: code = account_inactive, ya purana message)
bool _isAccountInactive(Response? response) {
  if (response?.statusCode != 403) return false;
  final data = response?.data;
  if (data is! Map) return false;
  if (data['code']?.toString() == 'account_inactive' ||
      data['force_logout'] == true) {
    return true;
  }
  final msg = (data['message'] ?? '').toString().toLowerCase();
  return msg.contains('account is inactive');
}

/// Token + selected property hatao aur Login screen par bhejo (ek hi baar, chahe kai API fail hon)
Future<void> _forceLogoutToLogin(String message) async {
  try {
    final box = Hive.isBoxOpen("userdata")
        ? Hive.box("userdata")
        : await Hive.openBox("userdata");
    await box.delete("token");
    await box.delete("selected_property_id");
  } catch (e) {
    log("Logout cleanup error: $e");
  }

  if (_isRedirectingToLogin) return;
  _isRedirectingToLogin = true;
  showErrorSnackBar(message);
  navigatorKey.currentState?.pushAndRemoveUntil(
    CupertinoPageRoute(builder: (_) => const LoginScreen()),
    (route) => false,
  );
  Future.delayed(const Duration(seconds: 2), () {
    _isRedirectingToLogin = false;
  });
}

Dio createDio() {
  Dio dio = Dio(
    // BaseOptions(
    //   connectTimeout: const Duration(seconds: 30),
    //   receiveTimeout: const Duration(seconds: 30),
    //   sendTimeout: const Duration(seconds: 30),
    // ),
  );
  dio.interceptors.add(
    PrettyDioLogger(
      requestBody: true,
      requestHeader: true,
      responseBody: true,
      responseHeader: true,
      error: true,
      compact: true,
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final box = Hive.isBoxOpen("userdata")
            ? Hive.box("userdata")
            : await Hive.openBox("userdata");
        final token = box.get("token");

        options.headers.addAll({
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          if (token != null && token.toString().isNotEmpty)
            "Authorization": "Bearer $token",
        });
        return handler.next(options);
      },
      onResponse: (response, handler) {
        return handler.next(response);
      },
      onError: (DioException error, handler) async {
        if (error.response?.statusCode == 401) {
          log("Token expired / Unauthenticated");
          await _forceLogoutToLogin("Session expired. Please log in again.");
          return handler.next(error);
        }

        // Admin ne account Inactive kar diya -> turant logout + login screen
        // (sirf "inactive" wala 403; role / permission wala 403 pehle jaisa hi)
        if (_isAccountInactive(error.response)) {
          log("Account inactive -> force logout");
          final data = error.response?.data;
          final msg = (data is Map && data['message'] != null)
              ? data['message'].toString()
              : "Your account is inactive. Please contact administration.";
          await _forceLogoutToLogin(msg);
          return handler.next(error);
        }
        String message = "Something went wrong";

        switch (error.type) {
          case DioExceptionType.connectionError:
            message =
                "No Internet Connection or Server is unreachable. Please check your network.";
            break;

          case DioExceptionType.connectionTimeout:
          case DioExceptionType.sendTimeout:
          case DioExceptionType.receiveTimeout:
            message =
                "Connection timed out. Server is taking too long to respond.";
            break;

          case DioExceptionType.cancel:
            message = "Request was cancelled.";
            break;

          case DioExceptionType.badResponse:
            try {
              final responseData = error.response?.data;

              log("ERROR RESPONSE: $responseData");

              if (responseData is Map) {
                // --------------------------------
                // Case 1: Validation errors (Prioritized)
                // --------------------------------
                if (responseData['errors'] is Map) {
                  final errors = responseData['errors'] as Map;
                  if (errors.isNotEmpty) {
                    final firstError = errors.values.first;
                    if (firstError is List && firstError.isNotEmpty) {
                      message = firstError.first.toString();
                    } else if (firstError != null) {
                      message = firstError.toString();
                    }
                  }
                }
                // --------------------------------
                // Case 2: Normal message fallback
                // --------------------------------
                else if (responseData['message'] != null) {
                  message = responseData['message'].toString();
                }
              }
            } catch (e) {
              log("Error while parsing DioException message: $e");
            }
            break;

          default:
            if (error.error is SocketException) {
              message =
                  "No Internet Connection or Server is unreachable. Please check your network.";
            } else {
              message = "Something went wrong. Please try again.";
            }
            break;
        }

        log("FINAL API ERROR MESSAGE: $message");

        showErrorSnackBar(message);

        return handler.next(error);
      },
    ),
  );
  return dio;
}






















// import 'dart:developer';

// import 'package:dio/dio.dart';
// import 'package:flutter/cupertino.dart';
// import 'package:hive/hive.dart';
// import 'package:pretty_dio_logger/pretty_dio_logger.dart';
// import 'package:property_care/OwnerScreen/login_screen.dart';
// import 'package:property_care/core/Utils/key.dart';
// import 'package:property_care/core/Utils/showMessage.dart';

// bool _isRedirectingToLogin = false;

// Dio createDio() {
//   Dio dio = Dio(
//     // BaseOptions(
//     //   connectTimeout: const Duration(seconds: 30),
//     //   receiveTimeout: const Duration(seconds: 30),
//     //   sendTimeout: const Duration(seconds: 30),
//     // ),
//   );
//   dio.interceptors.add(
//     PrettyDioLogger(
//       requestBody: true,
//       requestHeader: true,
//       responseBody: true,
//       responseHeader: true,
//       error: true,
//       compact: true,
//     ),
//   );

//   dio.interceptors.add(
//     InterceptorsWrapper(
//       onRequest: (options, handler) async {
//         final box = Hive.isBoxOpen("userdata")
//             ? Hive.box("userdata")
//             : await Hive.openBox("userdata");
//         final token = box.get("token");

//         options.headers.addAll({
//           'Content-Type': 'application/json',
//           'Accept': 'application/json',
//           if (token != null && token.toString().isNotEmpty)
//             "Authorization": "Bearer $token",
//         });
//         return handler.next(options);
//       },
//       onResponse: (response, handler) {
//         return handler.next(response);
//       },
//       onError: (DioException error, handler) async {
//         if (error.response?.statusCode == 401) {
//           log("Token expired / Unauthenticated");

//           final box = Hive.isBoxOpen("userdata")
//               ? Hive.box("userdata")
//               : await Hive.openBox("userdata");

//           // Token remove
//           await box.delete("token");

//           if (!_isRedirectingToLogin) {
//             _isRedirectingToLogin = true;
//             showErrorSnackBar("Session expired. Please log in again.");
//             // Login screen par bhejo
//             navigatorKey.currentState?.pushAndRemoveUntil(
//               CupertinoPageRoute(builder: (_) => const LoginScreen()),
//               (route) => false,
//             );

//             Future.delayed(const Duration(seconds: 2), () {
//               _isRedirectingToLogin = false;
//             });
//           }

//           return handler.next(error);
//         }
//         String message = "Something went wrong";

//         try {
//           final responseData = error.response?.data;

//           log("ERROR RESPONSE: $responseData");

//           if (responseData is Map) {
//             // --------------------------------
//             // Case 1: Validation errors (Prioritized)
//             // --------------------------------
//             if (responseData['errors'] is Map) {
//               final errors = responseData['errors'] as Map;
//               if (errors.isNotEmpty) {
//                 final firstError = errors.values.first;
//                 if (firstError is List && firstError.isNotEmpty) {
//                   message = firstError.first.toString();
//                 } else if (firstError != null) {
//                   message = firstError.toString();
//                 }
//               }
//             }
//             // --------------------------------
//             // Case 2: Normal message fallback
//             // --------------------------------
//             else if (responseData['message'] != null) {
//               message = responseData['message'].toString();
//             }
//           }
//         } catch (e) {
//           log("Error while parsing DioException message: $e");
//         }

//         log("FINAL API ERROR MESSAGE: $message");

//         showErrorSnackBar(message);

//         return handler.next(error);
//       },
//     ),
//   );
//   return dio;
// }
