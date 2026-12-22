import "dart:convert";
import "dart:io";

import "package:flutter_riverpod/flutter_riverpod.dart";

import "../models/schemaless/schemaless_events.dart";
import "irma_repository_provider.dart";

/// The logo for proof of age, per scheme.
final proofOfAgeLogosProvider =
    FutureProvider.autoDispose<Map<String, LogoImage?>>((ref) async {
      final repo = ref.watch(irmaRepositoryProvider);
      final configuration = await repo.getIrmaConfiguration().first;
      return {
        for (final scheme in configuration.schemeManagers.keys)
          scheme: await readProofOfAgeLogo(configuration.path, scheme),
      };
    });

/// The logo of the scheme's age verification credential, or null when [scheme]
/// has none. [schemesPath] is where irmago keeps the schemes.
Future<LogoImage?> readProofOfAgeLogo(String schemesPath, String scheme) async {
  final file = File(
    "$schemesPath/$scheme/pbdf/Issues/ageVerification/logo.png",
  );
  try {
    return LogoImage(
      base64: base64Encode(await file.readAsBytes()),
      mimeType: "image/png",
    );
  } on FileSystemException {
    return null;
  }
}
