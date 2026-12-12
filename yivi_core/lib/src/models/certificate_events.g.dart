// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'certificate_events.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$InstallCertificateEventToJson(
  InstallCertificateEvent instance,
) => <String, dynamic>{
  'type': instance.type,
  'pem_content': instance.pemContent,
};

Map<String, dynamic> _$RemoveCertificateEventToJson(
  RemoveCertificateEvent instance,
) => <String, dynamic>{
  'type': instance.type,
  'thumbprint': instance.thumbprint,
};
