// The links that open the app: its universal link hosts and its own URL
// scheme, and where the OpenID4VCI authorization comes back.

/// The universal link host in production.
const productionLinkHost = "open.yivi.app";

/// The universal link host on staging.
const stagingLinkHost = "open.staging.yivi.app";

/// The host of IRMA's universal links, still recognised in session links.
const legacyLinkHost = "irma.app";

/// The hosts whose universal links the app handles.
const universalLinkHosts = {productionLinkHost, stagingLinkHost};

/// The app's own URL scheme, which the auth session waits for.
const appUrlScheme = "app.yivi.open";

/// The path of the OpenID4VCI auth callback on a universal link host.
const authCallbackPath = "/-/auth-callback";

/// The auth callback as a universal link on [host].
String authCallbackUrl(String host) => "https://$host$authCallbackPath";

/// The auth callback as a universal link in production.
const productionAuthCallback = "https://$productionLinkHost$authCallbackPath";

/// The auth callback in the app's own scheme, where the bounce page sends
/// it.
const appAuthCallback = "$appUrlScheme://auth-callback";
