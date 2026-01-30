import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class AwsCredentials {
  String? awsAccessKeyId;
  String? awsSecretAccessKey;
  String? awsSessionToken;
  Map<String, String>? environment;
  Map<String, String>? containerCredentials;

  AwsCredentials({
    this.awsAccessKeyId,
    this.awsSecretAccessKey,
    this.awsSessionToken,
    this.environment,
    this.containerCredentials,
  }) {
    final env = environment ?? Platform.environment;
    environment ??= Platform.environment;
    awsAccessKeyId = awsAccessKeyId ?? env['AWS_ACCESS_KEY_ID'];
    awsSecretAccessKey = awsSecretAccessKey ?? env['AWS_SECRET_ACCESS_KEY'];

    var isInContainer = env['AWS_CONTAINER_CREDENTIALS_RELATIVE_URI'] != null;

    if ((isInContainer || containerCredentials != null) &&
        (awsAccessKeyId == null && awsSecretAccessKey == null)) {
      if (containerCredentials != null) {
        awsAccessKeyId = containerCredentials!['AccessKeyId'];
        awsSecretAccessKey = containerCredentials!['SecretAccessKey'];
        awsSessionToken = containerCredentials!['Token'];
      } else {
        throw ArgumentError(
          'Use AwsCredentials.fromEnvironment(environment) for ECS/container credentials.',
        );
      }
    }

    if (awsAccessKeyId == null || awsSecretAccessKey == null) {
      throw ArgumentError(
        'You must provide a valid Access Key and Secret for AWS.',
      );
    }
  }

  /// Creates [AwsCredentials] from environment, loading container credentials
  /// asynchronously when running in ECS/container.
  static Future<AwsCredentials> fromEnvironment([
    Map<String, String>? environment,
  ]) async {
    final env = environment ?? Platform.environment;
    final isInContainer = env['AWS_CONTAINER_CREDENTIALS_RELATIVE_URI'] != null;
    final hasKeys =
        env['AWS_ACCESS_KEY_ID'] != null &&
        env['AWS_SECRET_ACCESS_KEY'] != null;

    if (isInContainer && !hasKeys) {
      final data = await _getContainerCredentials(env);
      if (data != null) {
        return AwsCredentials(
          awsAccessKeyId: data['AccessKeyId'],
          awsSecretAccessKey: data['SecretAccessKey'],
          awsSessionToken: data['Token'],
          environment: environment,
        );
      }
    }
    return AwsCredentials(environment: environment);
  }

  static Future<Map<String, String>?> _getContainerCredentials(
    Map<String, String> environment,
  ) async {
    try {
      var relativeUri =
          environment['AWS_CONTAINER_CREDENTIALS_RELATIVE_URI'] ?? '';
      var url = Uri.parse('http://169.254.170.2$relativeUri');
      var response = await http.read(url);
      return Map<String, String>.from(
        json.decode(response) as Map<dynamic, dynamic>,
      );
    } catch (e) {
      print('failed to get container credentials.');
      return null;
    }
  }
}
