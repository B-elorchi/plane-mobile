// ignore_for_file: use_build_context_synchronously

import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plane/config/apis.dart';
import 'package:plane/config/const.dart';
import 'package:plane/services/dio_service.dart';
import 'package:plane/startup/dependency_resolver.dart';
import 'package:plane/utils/custom_toast.dart';
import 'package:plane/utils/enums.dart';
import 'package:plane/services/session_auth_service.dart';
import 'package:plane/services/shared_preference_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider(ChangeNotifierProviderRef<AuthProvider> this.ref);
  Ref ref;
  StateEnum sendCodeState = StateEnum.empty;
  StateEnum validateCodeState = StateEnum.empty;
  StateEnum googleAuthState = StateEnum.empty;
  StateEnum signInState = StateEnum.empty;
  StateEnum signUpState = StateEnum.empty;
  StateEnum resetPassState = StateEnum.empty;

  Future sendMagicCode({required String email, bool resend = false}) async {
    if (!resend) {
      sendCodeState = StateEnum.loading;
      notifyListeners();
    }

    try {
      final response = await DioConfig().dioServe(
        hasAuth: false,
        url: APIs.generateMagicLink,
        hasBody: true,
        httpMethod: HttpMethod.post,
        data: {
          'email': email,
        },
      );
      sendCodeState = StateEnum.success;
      log(response.data.toString());
      notifyListeners();
    } catch (e) {
      log(e.toString());
      sendCodeState = StateEnum.error;
      notifyListeners();
    }
  }

  Future<void> validateMagicCode(
      {required String key,
      required String token,
      required BuildContext context,
      required WidgetRef ref}) async {
    validateCodeState = StateEnum.loading;
    notifyListeners();
    try {
      // The UI passes `magic_<email>` as key (old API contract).
      final String email = key.startsWith('magic_') ? key.substring(6) : key;
      String session;
      try {
        session = await SessionAuthService.login(
            APIs.magicSignIn, {'email': email, 'code': token});
      } on PlaneAuthException catch (e) {
        // New users are created through the magic sign-up endpoint.
        if (e.message != 'USER_DOES_NOT_EXIST') rethrow;
        session = await SessionAuthService.login(
            APIs.magicSignUp, {'email': email, 'code': token});
      }
      await _startSession(session, ref);
      validateCodeState = StateEnum.success;
      notifyListeners();
    } catch (error) {
      log(error.toString());
      CustomToast.showToastWithColors(
        context,
        _errorMessage(error),
        toastType: ToastType.failure,
        maxHeight: 100,
      );
      validateCodeState = StateEnum.failed;
      notifyListeners();
    }
  }

  Future googleAuth(
      {required Map data,
      required BuildContext context,
      required WidgetRef ref}) async {
    try {
      googleAuthState = StateEnum.loading;
      notifyListeners();
      final Response response = await DioConfig().dioServe(
        hasAuth: false,
        url: APIs.googleAuth,
        hasBody: true,
        httpMethod: HttpMethod.post,
        data: data,
      );
      SharedPrefrenceServices.setTokens(
          accessToken: response.data["access_token"],
          refreshToken: response.data["refresh_token"]);
      // SharedPrefrenceServices.setUserID(response.data["user"]['id']);
      await DependencyResolver.resolve(ref: ref);
      googleAuthState = StateEnum.success;
      notifyListeners();
    } catch (e) {
      log(e.toString());

      CustomToast.showToast(
        context,
        message: 'Something went wrong, please try again.',
        toastType: ToastType.failure,
      );
      googleAuthState = StateEnum.failed;
      notifyListeners();
    }
  }

  Future signInWithEmailAndPassword(
      {required String email,
      required String password,
      required BuildContext context,
      required WidgetRef ref}) async {
    signInState = StateEnum.loading;
    notifyListeners();
    try {
      final session = await SessionAuthService.login(
          APIs.signIn, {'email': email, 'password': password});
      await _startSession(session, ref);
      signInState = StateEnum.success;
      notifyListeners();
    } catch (e) {
      log(e.toString());
      signInState = StateEnum.failed;
      notifyListeners();
      CustomToast.showToastWithColors(context, _errorMessage(e),
          toastType: ToastType.failure);
    }
  }

  Future sendForgotCode({required String email}) async {
    sendCodeState = StateEnum.loading;
    notifyListeners();
    log(email);
    try {
      final response = await DioConfig().dioServe(
        hasAuth: false,
        url: APIs.sendForgotPassCode,
        hasBody: true,
        httpMethod: HttpMethod.post,
        data: {'email': email},
      );
      sendCodeState = StateEnum.success;
      log(response.data.toString());
      notifyListeners();
    } on DioException catch (e) {
      log(e.response.toString());
      sendCodeState = StateEnum.failed;
      notifyListeners();
    }
  }

  Future signUpWithEmailAndPassword(
      {required String email,
      required String password,
      BuildContext? context,
      required WidgetRef ref}) async {
    signUpState = StateEnum.loading;
    notifyListeners();
    try {
      final session = await SessionAuthService.login(
          APIs.signUp, {'email': email, 'password': password});
      await _startSession(session, ref);
      signUpState = StateEnum.success;
      notifyListeners();
    } catch (e) {
      log(e.toString());
      signUpState = StateEnum.failed;
      notifyListeners();
      if (context != null) {
        CustomToast.showToast(
          context,
          message: _errorMessage(e),
          toastType: ToastType.failure,
        );
      }
    }
  }

  Future resetPassword(
      {required String password, required String token}) async {
    resetPassState = StateEnum.loading;
    notifyListeners();
    try {
      final response = await DioConfig().dioServe(
          hasAuth: false,
          url: APIs.resetPassword
              .replaceAll('\$UID', token)
              .replaceAll('\$TOKEN', token),
          hasBody: true,
          httpMethod: HttpMethod.post,
          data: {"new_password": password, "confirm_password": password});

      resetPassState = StateEnum.success;
      log(response.data.toString());
      ScaffoldMessenger.of(Const.globalKey.currentContext!).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully.'),
        ),
      );
      notifyListeners();
    } on DioException catch (err) {
      log(err.toString());
      resetPassState = StateEnum.failed;

      ScaffoldMessenger.of(Const.globalKey.currentContext!).showSnackBar(
        SnackBar(
          content: Text(err.response!.data['error']),
          backgroundColor: Colors.red,
        ),
      );
      notifyListeners();
    }
  }

  /// Stores the session and loads the user's data. Failures after a
  /// successful sign-in are reported as such, so they are not mistaken for
  /// a wrong password.
  Future<void> _startSession(String session, WidgetRef ref) async {
    await SharedPrefrenceServices.setTokens(
        accessToken: session, refreshToken: '');
    try {
      await DependencyResolver.resolve(ref: ref);
    } catch (e, stack) {
      log('DependencyResolver failed after sign-in: $e', stackTrace: stack);
      throw PlaneAuthException(
          null, 'Signed in, but loading your data failed: ${_describe(e)}');
    }
  }

  String _errorMessage(Object error) {
    if (error is PlaneAuthException) return error.readableMessage;
    return _describe(error);
  }

  /// Short, user visible description of any error, so a failed login on a
  /// device tells us what went wrong instead of a generic message.
  String _describe(Object error) {
    String text;
    if (error is PlaneAuthException) {
      text = error.readableMessage;
    } else if (error is DioException) {
      final status = error.response?.statusCode;
      final path = error.requestOptions.uri.path;
      final server = SessionAuthService.fromDioException(error);
      final detail = server.message.isNotEmpty
          ? server.readableMessage
          : (error.response?.data?.toString() ?? error.message ?? error.type.name);
      text = '${status ?? error.type.name} on $path: $detail';
    } else {
      text = error.toString();
    }
    return text.length > 300 ? '${text.substring(0, 300)}...' : text;
  }
}
