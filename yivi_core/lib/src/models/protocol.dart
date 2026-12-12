enum Protocol { irma, openid4vp, openid4vci }

final _byName = Protocol.values.asNameMap();

/// The protocol irmago names [name], or null for one this app does not know.
Protocol? protocolNamed(String name) => _byName[name];

String protocolToString(Protocol protocol) => protocol.name;

Protocol stringToProtocol(String protocol) =>
    protocolNamed(protocol) ?? (throw Exception("invalid protocol: $protocol"));
