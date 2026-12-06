import 'package:dio/dio.dart';
import 'package:movielog/data/models/check_result.dart';
import 'package:movielog/data/models/common_response.dart';
import 'package:movielog/data/models/create_member_request.dart';
import 'package:movielog/data/models/sign_up_models.dart';

class SignUpService {
  SignUpService(this._dio);
  final Dio _dio;

  Future<bool> checkNickname(String nickname) async {
    final encoded = Uri.encodeComponent(nickname.trim());
    final response = await _dio.get('/members/nickname/$encoded');
    return _parseAvailability(response.data);
  }

  Future<bool> checkEmail(String email) async {
    final encoded = Uri.encodeComponent(email.trim());
    final response = await _dio.get('/members/email/$encoded');
    return _parseAvailability(response.data);
  }

  bool _parseAvailability(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('중복 확인 응답 형식이 올바르지 않습니다.');
    }

    // The API wraps the availability flag in its common response envelope:
    // { isSuccess: true, result: { available: true } }.
    final result = data['result'];
    final payload = result is Map<String, dynamic> ? result : data;
    return CheckResult.fromJson(payload).available;
  }

  Future<CommonResponse<SignUpResult>> signUp(
    CreateMemberRequest request,
  ) async {
    final response = await _dio.post('/members', data: request.toJson());

    return CommonResponse<SignUpResult>.fromJson(
      response.data as Map<String, dynamic>,
      (value) => SignUpResult.fromJson(value as Map<String, dynamic>),
    );
  }
}

String writeSignUpErrorMessage(DioException error) =>
    readServerMessage(error.response?.data) ?? '회원가입에 실패했습니다. 잠시 후 다시 시도해 주세요.';
