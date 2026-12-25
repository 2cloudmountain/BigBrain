import 'dart:convert';

import '../../../domain/models/ai_request.dart';

const claudeModel = 'claude-sonnet-5-6';

/// Longest answer accepted, thinking included. Not a target: only the tokens
/// really written are billed.
const _maxTokens = 64000;

/// Builds the JSON body of a request to the Claude API:
///
/// {
///   "model": "claude-sonnet-5-6",
///   "system": "the instructions",
///   "messages": [{"role": "user", "content": [
///     {"type": "image", "source": {"type": "base64", ...}},
///     {"type": "text", "text": "..."}
///   ]}], ...
/// }
Map<String, Object?> buildClaudeBody(AiRequest request) => {
  'model': claudeModel,
  'max_tokens': _maxTokens,
  // The answer arrives in small pieces. Otherwise the connection would stay
  // silent for minutes, and the phone could cut it.
  'stream': true,
  // How much Claude thinks before answering.
  'output_config': {'effort': 'medium'},
  // If a safety filter declines the request by mistake, Claude tries again
  // with the model it recommends, within the same call.
  'fallbacks': 'default',
  'system': request.instructions,
  'messages': [
    {
      'role': 'user',
      'content': [
        for (final file in request.files)
          {
            'type': file.type == AiFileType.pdf ? 'document' : 'image',
            // JSON only holds text: base64 writes the bytes with letters and
            // digits (about 33 % longer).
            'source': {
              'type': 'base64',
              'media_type': file.type.mediaType,
              'data': base64Encode(file.bytes),
            },
          },
        // The API refuses an empty text.
        if (request.text.isNotEmpty) {'type': 'text', 'text': request.text},
      ],
    },
  ],
};

/// The smallest useful request: it proves that the key works, that it has
/// access to the model and that there is credit left.
Map<String, Object?> buildClaudeTestBody() => {
  'model': claudeModel,
  'max_tokens': 16,
  'output_config': {'effort': 'low'},
  'messages': [
    {'role': 'user', 'content': 'Réponds seulement : OK'},
  ],
};
