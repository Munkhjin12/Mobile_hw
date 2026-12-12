import 'package:flutter_test/flutter_test.dart';
import 'package:shatarplus/data/cloud.dart';
import 'package:shatarplus/mn.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Recovery handles the raw 500 response used by the Dart client', () {
    final failure = AuthRetryableFetchException(
      message:
          '{"code":"unexpected_failure","msg":"Error sending recovery email"}',
      statusCode: '500',
    );
    expect(recoveryRequestError(failure), Mn.recoveryMailError);
  });

  test('Recovery distinguishes network, server and rate-limit errors', () {
    expect(
      recoveryRequestError(AuthRetryableFetchException()),
      Mn.recoveryNetworkError,
    );
    expect(
      recoveryRequestError(const AuthException('server', statusCode: '503')),
      '${Mn.recoveryRequestFailed} (HTTP 503)',
    );
    expect(
      recoveryRequestError(const AuthException('too many', statusCode: '429')),
      Mn.emailRateLimit,
    );
  });
}
