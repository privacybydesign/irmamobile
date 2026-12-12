// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'credential_events.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$DeleteCredentialEventToJson(
  DeleteCredentialEvent instance,
) => <String, dynamic>{
  'hash_by_format': instance.hashByFormat.map(
    (k, e) => MapEntry(_$CredentialFormatEnumMap[k]!, e),
  ),
};

const _$CredentialFormatEnumMap = {
  CredentialFormat.idemix: 'idemix',
  CredentialFormat.sdjwtvc: 'dc+sd-jwt',
  CredentialFormat.sdjwtVcdm: 'vc+sd-jwt',
  CredentialFormat.msoMdoc: 'mso_mdoc',
};
