import "package:json_annotation/json_annotation.dart";

import "event.dart";

part "clear_all_data_event.g.dart";

@JsonSerializable(createFactory: false)
class ClearAllDataEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "ClearAllDataEvent";

  ClearAllDataEvent();

  @override
  Map<String, dynamic> toJson() => _$ClearAllDataEventToJson(this);
}
