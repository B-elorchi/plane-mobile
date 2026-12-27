import 'dart:developer';

import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import 'package:plane/models/user_profile_model.dart';
import 'package:plane/models/user_setting_model.dart';
import 'package:plane/services/dio_service.dart';

import '../config/apis.dart';
import '../utils/enums.dart';

class ProfileService {
  ProfileService(this.dio);
  DioConfig dio;

  Future<Either<UserProfile, DioException>> getProfile() async {
    try {
      final response = await dio.dioServe(
        hasAuth: true,
        url: '${APIs.baseApi}${APIs.profile}',
        hasBody: false,
        httpMethod: HttpMethod.get,
      );
      final Map<String, dynamic> user =
          Map<String, dynamic>.from(response.data);
      // Current Plane servers moved theme, onboarding state and last
      // workspace from /users/me/ to /users/me/profile/.
      try {
        final profile = await dio.dioServe(
          hasAuth: true,
          url: '${APIs.baseApi}${APIs.profile}profile/',
          hasBody: false,
          httpMethod: HttpMethod.get,
        );
        if (profile.data is Map) {
          for (final key in const [
            'theme',
            'is_onboarded',
            'onboarding_step',
            'last_workspace_id',
            'role',
          ]) {
            user[key] ??= profile.data[key];
          }
        }
      } on DioException catch (err) {
        log('users/me/profile/: ${err.response}');
      }
      return Left(UserProfile.fromMap(user));
    } on DioException catch (err) {
      log(err.response.toString());
      return Right(err);
    }
  }

  Future<Either<UserSettingModel, DioException>> getProfileSetting() async {
    try {
      final response = await dio.dioServe(
        hasAuth: true,
        url: '${APIs.baseApi}${APIs.profile}settings/',
        hasBody: false,
        httpMethod: HttpMethod.get,
      );
      return Left(UserSettingModel.fromJson(response.data));
    } on DioException catch (err) {
      log(err.response.toString());
      return Right(err);
    }
  }

  Future<Either<UserProfile, DioException>> updateProfile(
      {required Map data}) async {
    try {
      final response = await dio.dioServe(
          hasAuth: true,
          url: APIs.baseApi + APIs.profile,
          hasBody: true,
          httpMethod: HttpMethod.patch,
          data: data);
      return Left(UserProfile.fromMap(response.data));
    } on DioException catch (err) {
      log(err.response.toString());
      return Right(DioException(requestOptions: RequestOptions()));
    }
  }
}
