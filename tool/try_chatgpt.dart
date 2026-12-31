// Checks what "Sign in with ChatGPT" allows for an account (free or not),
// outside the app: sign-in, list of models, reading an image, JSON answer.
//
//   dart run tool/try_chatgpt.dart [--model <slug>] [--image <file>] [--forget]
//
// It sends two short requests, counted on the ChatGPT plan of the account that
// signs in: no API key. The tokens stay in memory and are revoked at the end.
// Only the ids of this tool are kept, in tool/output/chatgpt/ (ignored by Git);
// --forget erases them first, to sign in with another account.
//
// Doc: https://developers.openai.com/siwc/token-sharing-open-source
//
// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

const _auth = 'https://auth.openai.com';
const _api = 'https://api.openai.com/v1';
const _redirectUri = 'http://127.0.0.1:1455/auth/callback';
const _planScope = 'chatgpt.tokens.use.direct';
const _scopes =
    'openid profile email offline_access resource.invoke $_planScope';

/// Written in the test image: the model must read it back.
const _secretText = 'BRAIN 4827';

const _timeout = Duration(minutes: 3);
final _idsFile = File('tool/output/chatgpt/client.json');

/// A failure to show as is, without a stack trace.
class _Failure implements Exception {
  _Failure(this.message);
  final String message;
}

typedef _Tokens = ({String clientId, String access, String? refresh});

Future<void> main(List<String> args) async {
  String? model;
  String? imagePath;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--forget') {
      if (_idsFile.existsSync()) _idsFile.deleteSync();
    } else if (args[i] == '--model' && i + 1 < args.length) {
      model = args[++i];
    } else if (args[i] == '--image' && i + 1 < args.length) {
      imagePath = args[++i];
    } else {
      stderr.writeln(
        'Usage: dart run tool/try_chatgpt.dart '
        '[--model <slug>] [--image <file>] [--forget]',
      );
      exitCode = 64;
      return;
    }
  }

  final client = http.Client();
  _Tokens? tokens;
  try {
    final (bytes, mediaType) = _loadImage(imagePath);

    tokens = await _signIn(client);
    print('[OK] Sign-in, with the permission to use the ChatGPT plan.');

    final models = await _listModels(client, tokens.access);
    print('[OK] Models of this account: ${models.join(', ')}');
    model ??= models.first;
    print('     Used for the tests: $model');

    final imageOk = await _check('Image', () async {
      final answer = await _ask(client, tokens!.access, {
        'model': model,
        'input': [
          {
            'role': 'user',
            'content': [
              {
                'type': 'input_text',
                'text': 'Copy the text of this image, and nothing else.',
              },
              {
                'type': 'input_image',
                'image_url': 'data:$mediaType;base64,${base64Encode(bytes)}',
              },
            ],
          },
        ],
      });
      print('     Answer: $answer');
      if (imagePath == null && !answer.contains('4827')) {
        throw _Failure('The model did not read "$_secretText".');
      }
    });

    final jsonOk = await _check('JSON answer with a schema', () async {
      final answer = await _ask(client, tokens!.access, {
        'model': model,
        'input': [
          {'role': 'user', 'content': 'Write one flashcard: what is 2 + 2?'},
        ],
        'text': {
          'format': {
            'type': 'json_schema',
            'name': 'card',
            'strict': true,
            'schema': {
              'type': 'object',
              'properties': {
                'front': {'type': 'string'},
                'back': {'type': 'string'},
              },
              'required': ['front', 'back'],
              'additionalProperties': false,
            },
          },
        },
      });
      print('     Answer: $answer');
      if (jsonDecode(answer) case {'front': String _, 'back': String _}) return;
      throw _Failure('The answer does not follow the schema.');
    });

    if (!imageOk || !jsonOk) exitCode = 1;
  } on _Failure catch (failure) {
    print('[FAILED] ${failure.message}');
    exitCode = 1;
  } on Exception catch (error) {
    // Not the details: a network error can quote a URL.
    print('[FAILED] Unexpected error: ${error.runtimeType}');
    exitCode = 1;
  } finally {
    if (tokens != null) await _signOut(client, tokens);
    client.close();
  }
}

/// Runs a test and says how it went, so that the next one still runs.
Future<bool> _check(String name, Future<void> Function() test) async {
  try {
    await test();
    print('[OK] $name');
    return true;
  } on _Failure catch (failure) {
    print('[FAILED] $name: ${failure.message}');
  } on FormatException {
    print('[FAILED] $name: the answer is not valid JSON.');
  }
  return false;
}

(List<int>, String) _loadImage(String? path) {
  if (path == null) {
    final image = img.Image(width: 480, height: 120);
    img.fill(image, color: img.ColorRgb8(255, 255, 255));
    img.drawString(
      image,
      _secretText,
      font: img.arial48,
      color: img.ColorRgb8(0, 0, 0),
    );
    return (img.encodePng(image), 'image/png');
  }
  final mediaType = switch (path.split('.').last.toLowerCase()) {
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    _ => throw _Failure('The image must be a PNG, JPEG or WebP file.'),
  };
  final file = File(path);
  if (!file.existsSync()) throw _Failure('No such image: $path');
  return (file.readAsBytesSync(), mediaType);
}

// --- Sign-in (OAuth with PKCE) ---

Future<_Tokens> _signIn(http.Client client) async {
  final ids = _idsFile.existsSync()
      ? jsonDecode(_idsFile.readAsStringSync()) as Map<String, dynamic>
      : <String, dynamic>{'hostId': 'urn:uuid:${_uuid()}'};
  final savedClientId = ids['clientId'] as String?;
  final state = _random();
  final nonce = _random();
  final verifier = _random();

  final url = Uri.parse('$_auth/api/accounts/authorize').replace(
    queryParameters: {
      // The first sign-in registers this tool and returns its own client id.
      'client_id': savedClientId ?? 'dynamic_agent_client',
      if (savedClientId == null) 'agent_name_hint': 'BigBrain',
      'ext_agent_host_id': ids['hostId'] as String,
      'response_type': 'code',
      'redirect_uri': _redirectUri,
      'scope': _scopes,
      'resource': _api,
      'state': state,
      'nonce': nonce,
      'code_challenge_method': 'S256',
      'code_challenge': _base64Url(await _sha256(verifier)),
    },
  );

  final callback = await _waitForCallback(url, state);
  if (callback['error'] case final error?) {
    throw _Failure('Sign-in refused: $error');
  }
  final clientId = callback['client_id'] ?? savedClientId;
  final code = callback['code'];
  if (clientId == null || code == null) {
    throw _Failure('Incomplete sign-in answer (no code or no client id).');
  }
  if (savedClientId != null && clientId != savedClientId) {
    throw _Failure('Unexpected client id. Try again with --forget.');
  }
  _idsFile.parent.createSync(recursive: true);
  _idsFile.writeAsStringSync(jsonEncode({...ids, 'clientId': clientId}));

  final response = await client
      .post(
        Uri.parse('$_auth/api/accounts/oauth/token'),
        body: {
          'grant_type': 'authorization_code',
          'client_id': clientId,
          'code': code,
          'code_verifier': verifier,
          'redirect_uri': _redirectUri,
          'resource': _api,
        },
      )
      .timeout(_timeout);
  if (response.statusCode != 200) {
    throw _Failure('Token exchange: ${_describeError(response)}');
  }
  final json = jsonDecode(response.body) as Map<String, dynamic>;
  final tokens = (
    clientId: clientId,
    access: json['access_token'] as String,
    refresh: json['refresh_token'] as String?,
  );
  try {
    _checkIdToken(json['id_token'] as String, clientId, nonce);
    final granted = (json['scope'] as String? ?? '').split(' ');
    if (!granted.contains(_planScope)) {
      throw _Failure(
        'Signed in, but without the permission to use the ChatGPT plan '
        '(granted: ${granted.join(' ')}).',
      );
    }
  } on Object {
    await _signOut(client, tokens);
    rethrow;
  }
  return tokens;
}

/// Opens the browser and waits for it to come back to this computer.
Future<Map<String, String>> _waitForCallback(Uri url, String state) async {
  final expected = Uri.parse(_redirectUri);
  final HttpServer server;
  try {
    server = await HttpServer.bind(expected.host, expected.port);
  } on SocketException {
    throw _Failure('Port ${expected.port} is already used by another program.');
  }
  try {
    print('Sign in with the account to test, in the browser. If it does not');
    print('open, or for a private window, copy this address:\n$url\n');
    if (Platform.isMacOS) await Process.run('open', [url.toString()]);

    await for (final request in server.timeout(
      const Duration(minutes: 5),
      onTimeout: (sink) => sink.close(),
    )) {
      final query = request.uri.queryParameters;
      // Ignores the favicon, and any page that does not know the state.
      final valid =
          request.uri.path == expected.path && query['state'] == state;
      request.response
        ..statusCode = valid ? HttpStatus.ok : HttpStatus.notFound
        ..headers.contentType = ContentType.text
        ..write(valid ? 'You can close this tab.' : 'Not found');
      await request.response.close();
      if (valid) return query;
    }
    throw _Failure('No sign-in after 5 minutes.');
  } finally {
    await server.close(force: true);
  }
}

/// The signature is not checked: the token comes straight from OpenAI, over
/// HTTPS, and it is not used for anything else.
void _checkIdToken(String token, String clientId, String nonce) {
  final payload = utf8.decode(
    base64Url.decode(base64Url.normalize(token.split('.')[1])),
  );
  final claims = jsonDecode(payload) as Map<String, dynamic>;
  final audience = claims['aud'];
  final rightAudience = audience is List
      ? audience.contains(clientId)
      : audience == clientId;
  if (claims['iss'] != _auth || !rightAudience || claims['nonce'] != nonce) {
    throw _Failure('The identity token is not the expected one.');
  }
}

Future<void> _signOut(http.Client client, _Tokens tokens) async {
  final refresh = tokens.refresh;
  if (refresh == null) return;
  try {
    final configuration = await client
        .get(Uri.parse('$_auth/.well-known/openid-configuration'))
        .timeout(_timeout);
    final endpoint =
        (jsonDecode(configuration.body) as Map)['revocation_endpoint']
            as String;
    final response = await client
        .post(
          Uri.parse(endpoint),
          body: {
            'token': refresh,
            'token_type_hint': 'refresh_token',
            'client_id': tokens.clientId,
          },
        )
        .timeout(_timeout);
    if (response.statusCode == 200) {
      print('Signed out: the access is revoked.');
      return;
    }
  } on Object {
    // Same message as for a refusal, below.
  }
  print('Sign-out not confirmed: disconnect BigBrain in the ChatGPT settings.');
}

// --- API ---

/// The models offered to this account, in the order of the server.
Future<List<String>> _listModels(http.Client client, String token) async {
  final response = await client
      .get(
        Uri.parse('$_api/models'),
        headers: {'Authorization': 'Bearer $token'},
      )
      .timeout(_timeout);
  if (response.statusCode != 200) {
    throw _Failure('List of models: ${_describeError(response)}');
  }
  final json = jsonDecode(utf8.decode(response.bodyBytes));
  final models = [
    if (json case {'models': final List<dynamic> all})
      for (final model in all)
        if (model case {'slug': final String slug, 'visibility': 'list'}) slug,
  ];
  if (models.isEmpty) throw _Failure('No model is offered to this account.');
  return models;
}

/// Sends a request and returns the whole text of the streamed answer.
Future<String> _ask(
  http.Client client,
  String token,
  Map<String, Object?> body,
) async {
  final request = http.Request('POST', Uri.parse('$_api/responses'))
    ..headers['Authorization'] = 'Bearer $token'
    ..headers['Content-Type'] = 'application/json'
    // Both are required with a ChatGPT plan.
    ..body = jsonEncode({...body, 'store': false, 'stream': true});
  try {
    final response = await client.send(request).timeout(_timeout);
    if (response.statusCode != 200) {
      throw _Failure(_describeError(await http.Response.fromStream(response)));
    }
    final text = StringBuffer();
    final lines = response.stream
        .timeout(_timeout)
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data == '[DONE]') continue;
      final event = jsonDecode(data) as Map<String, dynamic>;
      switch (event['type']) {
        case 'response.output_text.delta':
          text.write(event['delta']);
        case 'response.completed':
          return text.toString();
        case 'response.failed' || 'response.incomplete' || 'error':
          final details = event['response'];
          throw _Failure(
            '${event['type']}: ${jsonEncode(details is Map ? details['error'] ?? details['incomplete_details'] : event)}',
          );
      }
    }
    throw _Failure('The answer stopped before the end.');
  } on TimeoutException {
    throw _Failure('No answer after ${_timeout.inMinutes} minutes.');
  } on http.ClientException {
    throw _Failure('The connection was lost.');
  }
}

/// Status, code and message of an error, with what it means when it is known.
String _describeError(http.Response response) {
  final body = utf8.decode(response.bodyBytes, allowMalformed: true);
  Object? code;
  try {
    if (jsonDecode(body) case {'error': {'code': final Object? value}}) {
      code = value;
    }
  } on FormatException {
    // Not JSON: the body is shown as is.
  }
  final meaning = switch (code) {
    'subscription_sharing_user_not_eligible' =>
      'this account cannot use its ChatGPT plan in other apps. ',
    'subscription_sharing_usage_limit_exceeded' =>
      'the usage limit is reached, see https://chatgpt.com/settings/usage. ',
    _ => '',
  };
  final requestId = response.headers['x-request-id'];
  return '${meaning}HTTP ${response.statusCode}'
      '${requestId == null ? '' : ' (request $requestId)'}: '
      '${body.length > 600 ? '${body.substring(0, 600)}…' : body}';
}

// --- Random values and hash ---

List<int> _randomBytes(int length) {
  final random = Random.secure();
  return List.generate(length, (_) => random.nextInt(256));
}

String _base64Url(List<int> bytes) =>
    base64UrlEncode(bytes).replaceAll('=', '');

String _random() => _base64Url(_randomBytes(32));

String _uuid() {
  final bytes = _randomBytes(16);
  bytes[6] = bytes[6] & 0x0f | 0x40;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return [
    hex.sublist(0, 4),
    hex.sublist(4, 6),
    hex.sublist(6, 8),
    hex.sublist(8, 10),
    hex.sublist(10),
  ].map((part) => part.join()).join('-');
}

/// Uses `openssl`, to avoid a new dependency for a single hash.
Future<List<int>> _sha256(String text) async {
  final process = await Process.start('openssl', [
    'dgst',
    '-sha256',
    '-binary',
  ]);
  process.stdin.write(text);
  await process.stdin.close();
  final hash = await process.stdout.expand((bytes) => bytes).toList();
  if (await process.exitCode != 0 || hash.length != 32) {
    throw _Failure('openssl could not compute the hash.');
  }
  return hash;
}
