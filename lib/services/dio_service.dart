// Dart imports:
import 'dart:async';
import 'dart:io';

// Package imports:
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:plane/config/const.dart';
import 'package:plane/screens/on_boarding/on_boarding_screen.dart';
import 'package:plane/services/shared_preference_service.dart';
import 'package:plane/utils/enums.dart';
import 'package:retry/retry.dart';

class DioConfig {
  // Static Dio created to directly access Dio client
  static Dio dio = Dio();
  static Dio getDio({
    dynamic data,
    bool hasAuth = true,
    bool hasBody = true,
  }) {
    Map<String, String> requestHeaders;

    // Passing Headers
    requestHeaders = {
      // 'Accept': 'application/json;charset=UTF-8',
      // Plane authenticates API requests with the session cookie obtained at
      // login (see SessionAuthService); it is stored in Const.accessToken.
      if (hasAuth && Const.accessToken != null) 'Cookie': Const.accessToken!,
      'Content-Type': 'application/json',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Credentials': 'true',
      'Access-Control-Allow-Headers': 'Content-Type',
      // 'User-Agent': Platform.isAndroid ? 'Android' : 'iOS',
    };

    BaseOptions options;
    // Adding Additional Options
    options = BaseOptions(
      receiveTimeout: const Duration(seconds: 15),
      connectTimeout: const Duration(seconds: 15),
      headers: requestHeaders,
    );

    // A client per request: the shared static client used to collect one
    // more interceptor per call, and every interceptor overwrote the body
    // of all later requests with its own data.
    final dio = Dio(options);
    DioConfig.dio = dio;
    dio.interceptors.add(
        // InterceptorsWrapper(onRequest:
        //     (RequestOptions options, RequestInterceptorHandler handler) async {
        //   if (hasBody) options.data = data;
        //   return handler.next(options);
        // }),
        InterceptorsWrapper(
      onRequest:
          (RequestOptions options, RequestInterceptorHandler handler) async {
        if (hasBody) options.data = data;
        return handler.next(options);
      },
      onError: (DioException error, ErrorInterceptorHandler handler) async {
        // bool isConnected = await ConnectionService.checkConnectivity();
        // if (!isConnected) {
        //   Navigator.push(
        //       Const.globalKey.currentContext!,
        //       MaterialPageRoute(
        //           builder: (ctx) => Scaffold(
        //                   body: errorState(
        //                 context: Const.globalKey.currentContext!,
        //               ))));
        // }
        // Plane's session authentication answers 403 (not 401) when the
        // session cookie is missing or expired.
        final responseData = error.response?.data;
        final bool notAuthenticated = error.response?.statusCode == 401 ||
            (error.response?.statusCode == 403 &&
                responseData is Map &&
                responseData['detail'].toString().contains(
                    'Authentication credentials were not provided'));
        if (notAuthenticated && Const.accessToken != null) {
          await SharedPrefrenceServices.instance.clear();
          Const.accessToken = '';
          Const.userId = null;
          Navigator.push(Const.globalKey.currentContext!,
              MaterialPageRoute(builder: (ctx) => const OnBoardingScreen()));
        }
        // Retrieve the error response data
        final errorResponse = error.response?.data;

        // Create a new DioError instance with the error response data
        final DioException newError = DioException(
          response: error.response,
          requestOptions: error.requestOptions,
          error: errorResponse,
        );

        // Return the new DioError instance
        handler.reject(newError);
      },
    )
        // DioFirebasePerformanceInterceptor(),
        );

    return dio;
  }

  Future<Response> dioServe({
    dynamic data,
    bool hasAuth = true,
    bool hasBody = true,
    required String url,
    HttpMethod httpMethod = HttpMethod.get,
  }) async {
    Response response;
    const timeoutDuration = Duration(seconds: 5);
    final dio = getDio(
      data: data,
      hasAuth: hasAuth,
      hasBody: hasBody,
    );
    try {
      response = await retry(
        () async {
          Response inResponse;
          switch (httpMethod) {
            case HttpMethod.get:
              inResponse = await dio.get(url).timeout(timeoutDuration);
              break;
            case HttpMethod.post:
              inResponse = await dio.post(url).timeout(timeoutDuration);
              break;
            case HttpMethod.put:
              inResponse = await dio.put(url).timeout(timeoutDuration);
              break;
            case HttpMethod.delete:
              inResponse = await dio.delete(url).timeout(timeoutDuration);
              break;
            case HttpMethod.patch:
              inResponse = await dio.patch(url).timeout(timeoutDuration);
              break;
            default:
              inResponse = await dio.get(url).timeout(timeoutDuration);
              break;
          }

          return inResponse;
        },
        // Retry on SocketException or TimeoutException
        retryIf: (e) => e is SocketException || e is TimeoutException,
      );
      return response;
    } finally {
      // dio.close();
    }
  }
}
