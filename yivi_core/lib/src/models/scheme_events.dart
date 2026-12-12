import "package:json_annotation/json_annotation.dart";

import "event.dart";

part "scheme_events.g.dart";

@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
class InstallSchemeEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "InstallSchemeEvent";

  final String url;

  final String publicKey;

  InstallSchemeEvent({required this.url, required this.publicKey});

  @override
  Map<String, dynamic> toJson() => _$InstallSchemeEventToJson(this);
}

@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
class RemoveSchemeEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "RemoveSchemeEvent";

  final String schemeId;

  RemoveSchemeEvent({required this.schemeId});

  @override
  Map<String, dynamic> toJson() => _$RemoveSchemeEventToJson(this);
}

@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
class RemoveRequestorSchemeEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "RemoveRequestorSchemeEvent";

  final String schemeId;

  RemoveRequestorSchemeEvent({required this.schemeId});

  @override
  Map<String, dynamic> toJson() => _$RemoveRequestorSchemeEventToJson(this);
}
