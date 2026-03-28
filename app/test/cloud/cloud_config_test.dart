import 'package:flutter_test/flutter_test.dart';
import 'package:remindam/src/cloud/cloud_config.dart';

void main() {
  test('an unset or empty statement base URL means the default page', () {
    expect(
      CloudConfig.statementBaseOrDefault(''),
      CloudConfig.defaultStatementBaseUrl,
    );
    expect(
      CloudConfig.statementBaseOrDefault('  '),
      CloudConfig.defaultStatementBaseUrl,
    );
  });

  test('a set statement base URL is used as given', () {
    expect(
      CloudConfig.statementBaseOrDefault('https://example.pages.dev/s/'),
      'https://example.pages.dev/s/',
    );
  });

  test('a build without cloud settings is a local book', () {
    expect(CloudConfig.fromEnvironment().isConfigured, isFalse);
    expect(
      CloudConfig.fromEnvironment().statementBaseUrl,
      CloudConfig.defaultStatementBaseUrl,
    );
  });
}
