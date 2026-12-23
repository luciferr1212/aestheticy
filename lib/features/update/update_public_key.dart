/// Embedded Ed25519 public key used to verify signed update manifests.
///
/// Replace `'REPLACE_ME'` with the 32-byte base64-encoded public key printed by
/// `dart run tool/gen_update_key.dart`. While this value is empty or
/// `'REPLACE_ME'`, in-app update checks remain disabled (`NotConfigured`).
library;

/// Base64-encoded 32-byte Ed25519 public key for verifying `latest.json.sig`.
const String kUpdatePublicKeyBase64 = 'Ti0lJC8/dglOoUvz4LBDccZ8UabiTJlHryxzBYZ4QdU=';
