import "package:flutter_test/flutter_test.dart";
import "package:yivi_core/src/widgets/surfaces/party_avatar.dart";

void main() {
  test("our drawings replace the logos of Je Gemeente and the foundation", () {
    expect(
      builtInIssuerLogo("/data/irma_configuration/pbdf/gemeente/logo.png"),
      "packages/yivi_core/assets/ui/issuers/gemeente.svg",
    );
    expect(
      builtInIssuerLogo("/data/irma_configuration/pbdf/pbdf/logo.png"),
      "packages/yivi_core/assets/ui/issuers/pbdf.svg",
    );
  });

  test("any other logo is left as it is", () {
    expect(builtInIssuerLogo(null), isNull);
    expect(
      builtInIssuerLogo("/data/irma_configuration/pbdf/nijmegen/logo.png"),
      isNull,
    );
    expect(
      builtInIssuerLogo(
        "/data/irma_configuration/pbdf/gemeente/Issues/address/logo.png",
      ),
      isNull,
    );
    expect(
      builtInIssuerLogo("/data/irma_configuration/irma-demo/gemeente/logo.png"),
      isNull,
    );
  });
}
