import "package:json_annotation/json_annotation.dart";

import "event.dart";

part "update_schemes_event.g.dart";

@JsonSerializable(createFactory: false)
class UpdateSchemesEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "UpdateSchemesEvent";

  UpdateSchemesEvent();

  @override
  Map<String, dynamic> toJson() => _$UpdateSchemesEventToJson(this);
}
