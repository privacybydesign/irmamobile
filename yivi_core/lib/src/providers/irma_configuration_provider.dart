import "package:flutter_riverpod/flutter_riverpod.dart";

import "../models/irma_configuration.dart";
import "irma_repository_provider.dart";

/// The IRMA scheme configuration (credential types, issuers, ...) as irmago
/// last sent it.
final irmaConfigurationProvider = StreamProvider<IrmaConfiguration>(
  (ref) => ref.watch(irmaRepositoryProvider).getIrmaConfiguration(),
);

/// Whether the scheme no longer issues the credential type
/// [credentialTypeId], because the type or its issuer has a DeprecatedSince in
/// the past. Such credentials can still be held and shown, but not obtained
/// again.
///
/// False while the configuration is loading, and for credential types that
/// are not in an IRMA scheme.
final isCredentialTypeDeprecatedProvider = Provider.family<bool, String>(
  (ref, credentialTypeId) =>
      ref
          .watch(irmaConfigurationProvider)
          .value
          ?.isDeprecated(credentialTypeId) ??
      false,
);
