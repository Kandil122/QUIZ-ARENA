import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

abstract class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;

  static AppException fromError(Object error) {
    if (error is AppException) return error;

    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'user-token-expired':
        case 'invalid-user-token':
        case 'user-token-revoked':
          return const Token();
        case 'too-many-requests':
          return const RateLimit();
        case 'network-request-failed':
          return const Network();
        case 'invalid-email':
        case 'weak-password':
        case 'email-already-in-use':
          return const Validation();
        default:
          return const Auth();
      }
    }

    if (error is DioException) {
      if (error.error case final AppException exception) return exception;

      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return const Timeout();
      }

      final statusCode = error.response?.statusCode;
      if (statusCode == 429) return const RateLimit();
      if (statusCode != null && statusCode >= 500) return const Server();
      if (statusCode == 400 || statusCode == 422) {
        return const InvalidParameter();
      }
      if (statusCode == 401) return const Token();
      if (statusCode == 403) return const Auth();
      if (statusCode == 409) return const Conflict();
      if (statusCode == 404) return const NoResults();

      return const Network();
    }

    if (error is FirebaseException) {
      switch (error.code) {
        case 'unauthenticated':
          return const Token();
        case 'permission-denied':
          return const Auth();
        case 'resource-exhausted':
          return const RateLimit();
        case 'deadline-exceeded':
        case 'cancelled':
          return const Timeout();
        case 'invalid-argument':
        case 'failed-precondition':
          return const InvalidParameter();
        case 'not-found':
          return const NoResults();
        case 'already-exists':
        case 'aborted':
          return const Conflict();
        case 'unavailable':
        case 'unknown':
          return const Network();
        default:
          return const Server();
      }
    }

    return const Server();
  }

  static AppException fromStorageError(Object error) {
    if (error is AppException) return error;
    return const Storage();
  }
}

class Network extends AppException {
  const Network([
    super.message = 'Check your internet connection and try again.',
  ]);
}

class Timeout extends AppException {
  const Timeout([super.message = 'The request timed out. Please try again.']);
}

class RateLimit extends AppException {
  const RateLimit([
    super.message = 'Too many requests. Please wait and try again.',
  ]);
}

class NoResults extends AppException {
  const NoResults([super.message = 'No matching results were found.']);
}

class InvalidParameter extends AppException {
  const InvalidParameter([super.message = 'One or more values are invalid.']);
}

class Token extends AppException {
  const Token([
    super.message = 'Your session is no longer valid. Please sign in again.',
  ]);
}

class Server extends AppException {
  const Server([super.message = 'A server error occurred. Please try again.']);
}

class Auth extends AppException {
  const Auth([
    super.message = 'Authentication failed. Please sign in and try again.',
  ]);
}

class Validation extends AppException {
  const Validation([super.message = 'Please check your input and try again.']);
}

class Conflict extends AppException {
  const Conflict([super.message = 'This action conflicts with existing data.']);
}

class Storage extends AppException {
  const Storage([
    super.message = 'Local data could not be accessed. Please try again.',
  ]);
}
