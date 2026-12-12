import "package:json_annotation/json_annotation.dart";

import "event.dart";

part "certificate_events.g.dart";

@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
class InstallCertificateEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "InstallCertificateEvent";

  final String type;

  final String pemContent;

  InstallCertificateEvent({required this.type, required this.pemContent});

  @override
  Map<String, dynamic> toJson() => _$InstallCertificateEventToJson(this);
}

@JsonSerializable(createFactory: false, fieldRename: FieldRename.snake)
class RemoveCertificateEvent extends Event implements BridgeEvent {
  @override
  String get wireName => "RemoveCertificateEvent";

  final String type;

  final String thumbprint;

  RemoveCertificateEvent({required this.type, required this.thumbprint});

  @override
  Map<String, dynamic> toJson() => _$RemoveCertificateEventToJson(this);
}
