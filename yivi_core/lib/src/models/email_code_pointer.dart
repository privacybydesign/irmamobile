import "../data/irma_repository.dart";
import "session.dart";

final _codePattern = RegExp(r"^[A-Za-z0-9]{6}$");

/// The link in the verification e-mail, for example
/// `https://open.yivi.app/-/email#code=ABC123`. The code sits in the fragment,
/// so it never reaches a server log. The link names no address: the code is
/// only ever used for the address the user asked a code for.
class EmailCodePointer implements Pointer {
  final String code;

  /// The credential type the e-mail issuer of this environment issues.
  final String credentialId;

  EmailCodePointer({required this.code, required this.credentialId});

  factory EmailCodePointer.fromUri(Uri uri) {
    String? code;
    try {
      code = Uri.splitQueryString(uri.fragment)["code"];
    } catch (_) {
      // Malformed percent-encoding, handled as a missing code.
    }
    if (code == null || !_codePattern.hasMatch(code)) {
      throw MissingPointer(details: "e-mail link without a valid code");
    }

    final scheme = uri.host == "open.staging.yivi.app"
        ? "pbdf-staging"
        : "pbdf";
    return EmailCodePointer(
      code: code.toUpperCase(),
      credentialId: "$scheme.sidn-pbdf.email",
    );
  }

  @override
  Future<void> validate({
    required IrmaRepository irmaRepository,
    RequestorInfo? requestor,
  }) async {}
}
