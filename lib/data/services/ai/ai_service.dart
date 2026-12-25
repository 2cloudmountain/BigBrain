import '../../../domain/models/ai_request.dart';

/// An AI that answers requests, whoever provides it.
///
/// "interface": the other classes only know this type, so a provider can be
/// added or replaced without changing them.
abstract interface class AiService {
  /// Sends [request] and waits for the whole answer (it can take minutes).
  ///
  /// Throws an AiException if there is no complete answer.
  Future<AiResponse> ask(AiRequest request);
}
