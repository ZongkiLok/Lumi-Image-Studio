import Foundation

struct Failure: LocalizedError {
  let message: String
  init(_ m: String) { message = m }
  var errorDescription: String? { message }
}
struct ReferenceImage: Identifiable {
  let id = UUID()
  let name: String
  let data: Data
  let mime: String
}
final class ImageService: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  let base: URL
  init(_ address: String) throws {
    guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
      url.scheme == "https", url.host?.isEmpty == false, url.user == nil, url.password == nil,
      url.query == nil, url.fragment == nil
    else {
      throw Failure("请在设置中填写 HTTPS API 地址，例如 https://example.com/v1")
    }
    base = url
  }
  func urlSession(
    _ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
  ) { completionHandler(nil) }
  func request(
    _ path: String, key: String, fields: [String: Any]? = nil, refs: [ReferenceImage] = []
  ) throws -> URLRequest {
    guard !key.isEmpty else { throw Failure("请在设置中填写 API Key") }
    var r = URLRequest(url: base.appendingPathComponent(path), timeoutInterval: 360)
    r.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
    guard let f = fields else { return r }
    r.httpMethod = "POST"
    if refs.isEmpty {
      r.setValue("application/json", forHTTPHeaderField: "Content-Type")
      r.httpBody = try JSONSerialization.data(withJSONObject: f)
    } else {
      let b = "Lumi-" + UUID().uuidString
      r.setValue("multipart/form-data; boundary=" + b, forHTTPHeaderField: "Content-Type")
      var d = Data()
      func add(_ s: String) { d.append(Data(s.utf8)) }
      for (k, v) in f {
        add("--\(b)\r\nContent-Disposition: form-data; name=\"\(k)\"\r\n\r\n\(v)\r\n")
      }
      for (i, x) in refs.enumerated() {
        let field = refs.count == 1 ? "image" : "image[]"
        let ext = x.mime == "image/png" ? "png" : "jpg"
        add(
          "--\(b)\r\nContent-Disposition: form-data; name=\"\(field)\"; filename=\"ref\(i).\(ext)\"\r\nContent-Type: \(x.mime)\r\n\r\n"
        )
        d.append(x.data)
        add("\r\n")
      }
      add("--\(b)--\r\n")
      r.httpBody = d
    }
    return r
  }
  func send(_ r: URLRequest) async throws -> Data {
    let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    let (d, response) = try await session.data(for: r)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard (200..<300).contains(status) else {
      throw Failure(
        " HTTP \(status) · "
          + ([401: "请检查密钥及令牌分组", 403: "当前分组没有权限", 429: "请求过多或额度不足", 502: "服务端生成失败，请稍后重试"][status]
            ?? "请检查网络和接口状态"))
    }
    return d
  }
  func models(_ key: String) async throws -> [String] {
    struct R: Decodable {
      struct I: Decodable { let id: String }
      let data: [I]
    }
    let ids = try JSONDecoder().decode(R.self, from: await send(request("models", key: key))).data
      .map(\.id).filter { !$0.isEmpty }.sorted(by: >)
    guard !ids.isEmpty else { throw Failure("API 未返回模型，请手动填写模型 ID") }
    return ids
  }
  func generate(
    key: String, model: String, prompt: String, size: String, quality: String,
    refs: [ReferenceImage]
  ) async throws -> Data {
    let r = try request(
      refs.isEmpty ? "images/generations" : "images/edits", key: key,
      fields: ["model": model, "prompt": prompt, "size": size, "quality": quality, "n": 1],
      refs: refs)
    struct R: Decodable {
      struct I: Decodable {
        let b64_json: String?
        let url: String?
      }
      let data: [I]
    }
    let x = try JSONDecoder().decode(R.self, from: await send(r))
    if let b = x.data.first?.b64_json, let d = Data(base64Encoded: b) { return d }
    if let s = x.data.first?.url, let u = URL(string: s), u.scheme == "https" {
      return try await send(URLRequest(url: u))
    }
    throw Failure("接口没有返回图片")
  }
}
