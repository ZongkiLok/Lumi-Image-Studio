import Foundation
import Security

enum KeychainStore {
  static let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "io.github.zongkilok.lumi",
    kSecAttrAccount as String: "provider-config-v1",
  ]
  static func get() -> String? {
    var q = query
    q[kSecReturnData as String] = true
    var out: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data
    else { return nil }
    return String(data: data, encoding: .utf8)
  }
  static func set(_ key: String) throws {
    let change = [kSecValueData as String: Data(key.utf8)]
    var status = SecItemUpdate(query as CFDictionary, change as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(query.merging(change) { _, v in v } as CFDictionary, nil)
    }
    guard status == errSecSuccess, get() == key else { throw Failure("钥匙串保存失败") }
  }
}
