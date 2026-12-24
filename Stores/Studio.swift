import SwiftUI
import UniformTypeIdentifiers

@MainActor final class ImageStudioViewModel: ObservableObject {
  @Published var draft = ""
  @Published var status = ""
  @Published var preset = "自动"
  @Published var prompt = ""
  @Published var model = "请先配置 API"
  @Published var models = [String]()
  @Published var size = "1024x1024"
  @Published var quality = "high"
  @Published var refs = [ReferenceImage]()
  @Published var result: NSImage?
  @Published var busy = false
  @Published var notice = ""
  @Published var ready = false
  @Published var files = [URL]()
  @Published var current: URL?
  struct Config: Codable {
    let address: String
    let key: String
    let custom: String
  }
  @Published var address = ""
  @Published var custom = ""
  @Published var connecting = false
  private var active: Config?
  let dir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("Lumi Image Studio")
  let sizes = [
    "自动", "1024x1024 · 1K 方形", "2048x2048 · 2K 方形", "1920x1080 · 全高清 16:9", "2560x1440 · QHD 16:9",
    "3840x2160 · 4K UHD 16:9", "1920x1200 · 16:10", "2560x1600 · 16:10", "1536x1024 · 3:2",
    "1024x1536 · 2:3", "1080x1920 · 9:16", "自定义",
  ]
  var requestSize: String? {
    if preset == "自动" { return "auto" }
    if preset != "自定义" { return String(preset.prefix(while: { $0 != " " })) }
    let raw = size.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      .replacingOccurrences(of: "×", with: "x")
    let dims = raw.split(separator: "x").compactMap { Int($0) }
    guard dims.count == 2, dims.allSatisfy({ (64...4096).contains($0) }),
      raw == "\(dims[0])x\(dims[1])"
    else { return nil }
    return raw
  }
  init() {
    files =
      ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil))
      ?? []).filter { $0.pathExtension == "png" }.sorted {
        $0.lastPathComponent > $1.lastPathComponent
      }
    if let f = files.first { select(f) }
  }
  func connect(_ newKey: String? = nil) async throws {
    guard !connecting else { throw Failure("正在连接") }
    connecting = true
    defer { connecting = false }
    let config: Config
    if let newKey {
      config = Config(
        address: address.trimmingCharacters(in: .whitespacesAndNewlines), key: newKey,
        custom: custom.trimmingCharacters(in: .whitespacesAndNewlines))
    } else if let saved = KeychainStore.get() {
      config = try JSONDecoder().decode(Config.self, from: Data(saved.utf8))
      address = config.address
      custom = config.custom
    } else {
      throw Failure("请点击设置，填写 API 地址和密钥")
    }
    let service = try ImageService(config.address)
    guard !config.key.isEmpty else { throw Failure("请填写 API Key") }
    let ids = config.custom.isEmpty ? try await service.models(config.key) : [config.custom]
    if newKey != nil {
      try KeychainStore.set(String(decoding: try JSONEncoder().encode(config), as: UTF8.self))
    }
    active = config
    models = ids
    if !ids.contains(model) { model = ids[0] }
    ready = true
    notice = ""
  }
  func select(_ f: URL) {
    current = f
    result = NSImage(contentsOf: f)
  }
  func add(_ urls: [URL]) {
    for u in urls {
      guard refs.count < 8 else {
        notice = "最多添加 8 张参考图"
        return
      }
      guard let d = try? Data(contentsOf: u), d.count < 30_000_000,
        let rep = NSBitmapImageRep(data: d)
      else {
        notice = "请选择小于 30 MB 的图片"
        continue
      }
      let jpg = d.starts(with: [255, 216])
      guard
        let data = jpg || d.starts(with: [137, 80, 78, 71])
          ? d : rep.representation(using: .png, properties: [:]), data.count < 30_000_000
      else {
        notice = "图片转换失败或文件过大"
        continue
      }
      refs.append(
        ReferenceImage(
          name: u.lastPathComponent, data: data, mime: jpg ? "image/jpeg" : "image/png"))
    }
  }
  func pick() {
    let p = NSOpenPanel()
    p.allowsMultipleSelection = true
    p.allowedContentTypes = [.png, .jpeg, .heic, .webP]
    if p.runModal() == .OK { add(p.urls) }
  }
  func generate() {
    guard !busy, let config = active, let api = try? ImageService(config.address) else { return }
    guard let size = requestSize else {
      notice = "请输入宽x高，每边 64 到 4096 像素"
      return
    }
    busy = true
    notice = ""
    Task {
      defer { busy = false }
      do {
        let bytes = try await api.generate(
          key: config.key, model: model, prompt: prompt, size: size, quality: quality, refs: refs)
        guard let rep = NSBitmapImageRep(data: bytes),
          let data = bytes.starts(with: [137, 80, 78, 71])
            ? bytes : rep.representation(using: .png, properties: [:])
        else { throw Failure("回图无法解码") }
        result = NSImage(data: data)
        current = nil
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(
          "Lumi-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(5)).png")
        try data.write(to: url, options: .atomic)
        files.insert(url, at: 0)
        current = url
      } catch { notice = error.localizedDescription }
    }
  }
  func export() {
    let p = NSSavePanel()
    p.allowedContentTypes = [.png]
    p.nameFieldStringValue = current?.lastPathComponent ?? "Lumi.png"
    if p.runModal() == .OK, let url = p.url {
      do {
        if let current {
          try Data(contentsOf: current).write(to: url, options: .atomic)
        } else if let d = result?.tiffRepresentation,
          let png = NSBitmapImageRep(data: d)?.representation(using: .png, properties: [:])
        {
          try png.write(to: url)
        }
      } catch { notice = error.localizedDescription }
    }
  }
}
