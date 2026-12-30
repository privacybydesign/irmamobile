import "package:flutter_riverpod/flutter_riverpod.dart";

import "../models/credential_store.dart";
import "../util/string.dart";
import "irma_repository_provider.dart";

// Credentials that require onboard NFC issuance (passport, ID card, driving
// licence) stay in the store on devices without NFC hardware (e.g. iPads).
// The add-data screen greys them out and explains, on tap, that the device
// cannot load them without NFC — see `AddDataSheet` and
// `nfcAvailableProvider`.
final credentialStoreProvider = StreamProvider<List<CredentialStoreItem>>(
  (ref) => ref.watch(irmaRepositoryProvider).getCredentialStoreItems(),
);

/// Which environment a credential comes from, as the attribute index divides
/// them (portal.yivi.app/attribute-index): production `pbdf`, staging
/// `pbdf-staging` and demo `irma-demo`. Staging and demo credentials share their
/// names with production ones, so each gets a section of its own at the bottom.
enum CredentialStoreSource { production, staging, demo }

class CredentialStoreCategory {
  final String category;
  final List<CredentialStoreItem> items;
  final CredentialStoreSource source;

  CredentialStoreCategory({
    required this.category,
    required this.items,
    this.source = CredentialStoreSource.production,
  });
}

// The category text irmago resolves for the personal section, across the
// supported languages. Category strings now arrive resolved to the effective
// app language (no translation map), so the personal section is recognised by
// its resolved name rather than a fixed "en" lookup.
//
// This matches on display text because the resolved DTO carries no stable
// category key: if a scheme rewords one of these, or adds a category
// translation in a language not listed here, the personal section silently
// sorts alphabetically instead of first. Pinned by
// test/credential_store_category_order_test.dart so that change fails loudly;
// the durable fix is a category identifier on irmago's side.
const _personalCategoryNames = {"Personal", "Persoonlijk", "Persönlich"};

final groupedCredentialStoreProvider =
    StreamProvider<List<CredentialStoreCategory>>((ref) async* {
      final all = await ref.watch(credentialStoreProvider.future);

      final categorized = <String, List<CredentialStoreItem>>{};
      for (final item in all) {
        if (_credentialSourceOf(item.credential.credentialId) !=
            CredentialStoreSource.production) {
          continue;
        }
        final category = item.credential.category ?? "";
        categorized.putIfAbsent(category, () => []).add(item);
      }

      // irmago builds the store by iterating a Go map, so it arrives in a
      // different order on every start. Sort it here: the personal section
      // first, then the other categories alphabetically, credentials without a
      // category last; within a section by name.
      final sections =
          categorized.entries
              .map(
                (e) => CredentialStoreCategory(
                  category: e.key,
                  items: e.value..sort(_byName),
                ),
              )
              .toList()
            ..sort(_bySection);

      // Staging, then demo: the attribute index's own order.
      final separate = [
        for (final source in [
          CredentialStoreSource.staging,
          CredentialStoreSource.demo,
        ])
          CredentialStoreCategory(
            category: "",
            items: [
              for (final item in all)
                if (_credentialSourceOf(item.credential.credentialId) == source)
                  item,
            ]..sort(_byName),
            source: source,
          ),
      ].where((section) => section.items.isNotEmpty);

      yield [...sections, ...separate];
    });

/// The item of the credential type [credentialId] in [store]; null when it
/// has none.
CredentialStoreItem? storeItemOf(
  List<CredentialStoreCategory>? store,
  String credentialId,
) {
  for (final group in store ?? const <CredentialStoreCategory>[]) {
    for (final item in group.items) {
      if (item.credential.credentialId == credentialId) return item;
    }
  }
  return null;
}

/// As [storeItemOf], once the credential store has loaded; null too when it
/// fails to.
Future<CredentialStoreItem?> loadStoreItem(
  ProviderContainer container,
  String credentialId,
) async {
  // Listened to while waiting, so the store stays loaded until it is there.
  final subscription = container.listen(
    groupedCredentialStoreProvider.future,
    (_, _) {},
  );
  try {
    return storeItemOf(await subscription.read(), credentialId);
  } catch (_) {
    return null;
  } finally {
    subscription.close();
  }
}

/// The environment of the scheme [credentialId] belongs to, the first part of
/// the id. The attribute index names its staging and demo schemes
/// `pbdf-staging` and `irma-demo`.
CredentialStoreSource _credentialSourceOf(String credentialId) {
  final scheme = credentialId.split(".").first;
  if (scheme.endsWith("-staging")) return CredentialStoreSource.staging;
  if (scheme.endsWith("-demo")) return CredentialStoreSource.demo;
  return CredentialStoreSource.production;
}

int _sectionRank(CredentialStoreCategory section) {
  if (_personalCategoryNames.contains(section.category)) return 0;
  return section.category.isEmpty ? 2 : 1;
}

int _bySection(CredentialStoreCategory a, CredentialStoreCategory b) {
  final byRank = _sectionRank(a).compareTo(_sectionRank(b));
  return byRank != 0 ? byRank : _compareText(a.category, b.category);
}

int _byName(CredentialStoreItem a, CredentialStoreItem b) {
  final byName = _compareText(a.credential.name, b.credential.name);
  // Two credentials can share a name; the id keeps their order fixed too.
  return byName != 0
      ? byName
      : a.credential.credentialId.compareTo(b.credential.credentialId);
}

/// Case-insensitive, so "e-mail" and "E-mail" do not sort apart.
int _compareText(String a, String b) {
  final folded = compareIgnoringCase(a, b);
  return folded != 0 ? folded : a.compareTo(b);
}
