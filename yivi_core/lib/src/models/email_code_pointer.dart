import "../data/irma_repository.dart";
import "session.dart";

final _codePattern = RegExp(r"^[A-Za-z0-9]{6}$");

/// The link in the verification e-mail, for example
/// `https://open.yivi.app/-/email#code=ABC123&credential=pbdf.sidn-pbdf.email`.
/// The code sits in the fragment, so it never reaches a server log. The link
/// names no address: the code is only ever used for the address the user asked
/// a code for.
class EmailCodePointer implements Pointer {
  final String code;

  /// The credential type the link says it is about. Anyone can make a link, so
  /// this is not to be trusted by itself.
  final String? credentialId;

  EmailCodePointer({required this.code, this.credentialId});

  factory EmailCodePointer.fromUri(Uri uri) {
    var params = const <String, String>{};
    try {
      params = Uri.splitQueryString(uri.fragment);
    } catch (_) {
      // Malformed percent-encoding, handled as a missing code.
    }
    final code = params["code"];
    if (code == null || !_codePattern.hasMatch(code)) {
      throw MissingPointer(details: "e-mail link without a valid code");
    }

    return EmailCodePointer(
      code: code.toUpperCase(),
      credentialId: params["credential"],
    );
  }

  @override
  Future<void> validate({
    required IrmaRepository irmaRepository,
    RequestorInfo? requestor,
  }) async {}
}
