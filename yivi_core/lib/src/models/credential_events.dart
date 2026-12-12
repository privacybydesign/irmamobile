import "package:json_annotation/json_annotation.dart";

import "event.dart";
import "log_entry.dart";

part "credential_events.g.dart";

@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
class DeleteCredentialEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "DeleteCredentialEvent";

  DeleteCredentialEvent({required this.hashByFormat});

  final Map<CredentialFormat, String> hashByFormat;

  @override
  Map<String, dynamic> toJson() => _$DeleteCredentialEventToJson(this);
}
