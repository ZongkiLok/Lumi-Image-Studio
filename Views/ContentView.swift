import SwiftUI

struct ContentView: View {
  @EnvironmentObject var vm: ImageStudioViewModel
  var body: some View {
    HStack(spacing: 0) {
      Composer().frame(width: 355).background(.regularMaterial)
      Divider()
      CanvasView()
    }.tint(.indigo)
      .toolbar {
        ToolbarItem { SettingsLink { Label("设置", systemImage: "gearshape") } }
      }
  }
}
struct Composer: View {
  @EnvironmentObject var vm: ImageStudioViewModel
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 40, height: 40)
          .clipShape(RoundedRectangle(cornerRadius: 10))
        VStack(alignment: .leading) {
          Text("Lumi").font(.title2.bold())
          Text(vm.ready ? "已配置 · \(vm.models.count) 个模型" : "API 设置").font(.caption)
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button {
          Task { do { try await vm.connect() } catch { vm.notice = error.localizedDescription } }
        } label: {
          Image(systemName: "arrow.clockwise")
        }.help("刷新模型")
      }
      Divider()
      Text("图像模型").bold()
      Picker("图像模型", selection: $vm.model) {
        ForEach(vm.models.isEmpty ? [vm.model] : vm.models, id: \.self) { Text($0) }
      }.labelsHidden().frame(maxWidth: .infinity).controlSize(.large)
      HStack {
        Text("提示词").bold()
        Spacer()
        Text("\(vm.prompt.count) 字").foregroundStyle(.secondary)
      }
      ZStack(alignment: .topLeading) {
        if vm.prompt.isEmpty {
          Text("描述画面，或说明想修改的地方…").foregroundStyle(.tertiary).padding(.leading, 5)
        }
        TextEditor(text: $vm.prompt).scrollContentBackground(.hidden).font(.system(size: 15))
      }.padding(10).frame(minHeight: 85, maxHeight: .infinity).background(
        .background, in: RoundedRectangle(cornerRadius: 10))
      HStack {
        Text("参考图").bold()
        Text("\(vm.refs.count)/8").foregroundStyle(.secondary)
        Spacer()
        Button("添加图片") { vm.pick() }.keyboardShortcut("o")
      }
      ZStack {
        RoundedRectangle(cornerRadius: 10).strokeBorder(
          .secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        if vm.refs.isEmpty {
          Button {
            vm.pick()
          } label: {
            Label("拖入图片或点击选择", systemImage: "photo.badge.plus").frame(
              maxWidth: .infinity, maxHeight: .infinity
            ).contentShape(Rectangle())
          }.buttonStyle(.plain).foregroundStyle(.secondary)
        } else {
          ScrollView(.horizontal) {
            HStack {
              ForEach(vm.refs) { ref in
                ZStack(alignment: .topTrailing) {
                  if let img = NSImage(data: ref.data) {
                    Image(nsImage: img).resizable().scaledToFill().frame(width: 72, height: 62)
                      .clipShape(RoundedRectangle(cornerRadius: 7))
                  }
                  Button {
                    vm.refs.removeAll { $0.id == ref.id }
                  } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.white, .black)
                  }.buttonStyle(.plain).help("移除 " + ref.name)
                }
              }
            }.padding(6)
          }
        }
      }.frame(height: 78).dropDestination(for: URL.self) { urls, _ in
        vm.add(urls.filter { $0.isFileURL })
        return true
      }
      Picker("尺寸", selection: $vm.preset) { ForEach(vm.sizes, id: \.self) { Text($0) } }
      if vm.preset == "自定义" { TextField("宽x高，例如 1536x1024", text: $vm.size) }
      Picker("品质", selection: $vm.quality) {
        Text("快速").tag("low")
        Text("标准").tag("medium")
        Text("高清").tag("high")
      }.pickerStyle(.segmented)
      Button {
        vm.generate()
      } label: {
        Label(vm.busy ? "生成中…" : vm.refs.isEmpty ? "生成图片" : "参考生图", systemImage: "sparkles").font(
          .headline
        ).frame(maxWidth: .infinity).padding(.vertical, 5)
      }.controlSize(.large).buttonStyle(.borderedProminent).keyboardShortcut(
        .return, modifiers: .command
      ).disabled(
        !vm.ready || vm.busy || vm.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }.padding(20)
  }
}
struct CanvasView: View {
  @EnvironmentObject var vm: ImageStudioViewModel
  var body: some View {
    VStack(spacing: 16) {
      HStack {
        Text("预览").font(.title3.bold())
        if let r = vm.result?.representations.first {
          Text("\(r.pixelsWide) × \(r.pixelsHigh)").foregroundStyle(.secondary)
        }
        Spacer()
        Button("用作参考") { if let f = vm.current { vm.add([f]) } }.disabled(vm.current == nil)
        Button("另存为…") { vm.export() }.disabled(vm.result == nil).keyboardShortcut("s")
      }
      ZStack {
        RoundedRectangle(cornerRadius: 18).fill(
          LinearGradient(
            colors: [
              Color.indigo.opacity(0.11), Color.purple.opacity(0.045), Color.orange.opacity(0.09),
            ], startPoint: .topLeading, endPoint: .bottomTrailing))
        if let im = vm.result {
          Image(nsImage: im).resizable().scaledToFit().padding(12)
        } else {
          VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 100, height: 100)
              .clipShape(RoundedRectangle(cornerRadius: 23)).shadow(
                color: .indigo.opacity(0.22), radius: 16, y: 9)
            Text("从一句描述开始").font(.title2.bold())
            Text("输入提示词后按 ⌘ Return 生成图片").foregroundStyle(.secondary)
          }
        }
        if vm.busy {
          ProgressView("正在生成图片…").padding(22).background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
      if !vm.notice.isEmpty { Text(vm.notice).foregroundStyle(.orange).textSelection(.enabled) }
      HStack {
        Text("最近生成").bold()
        Spacer()
        Button("打开图片文件夹") {
          try? FileManager.default.createDirectory(at: vm.dir, withIntermediateDirectories: true)
          NSWorkspace.shared.open(vm.dir)
        }.buttonStyle(.link)
      }
      if vm.files.isEmpty {
        Text("生成后自动保存到「图片 / Lumi Image Studio」").foregroundStyle(.secondary).frame(height: 60)
      } else {
        ScrollView(.horizontal) {
          LazyHStack {
            ForEach(vm.files, id: \.self) { url in
              Button {
                vm.select(url)
              } label: {
                if let img = NSImage(contentsOf: url) {
                  Image(nsImage: img).resizable().scaledToFill().frame(width: 92, height: 66)
                    .clipShape(RoundedRectangle(cornerRadius: 8)).overlay(
                      RoundedRectangle(cornerRadius: 8).stroke(
                        vm.current == url ? Color.indigo : .clear, lineWidth: 3))
                }
              }.buttonStyle(.plain)
            }
          }
        }.frame(height: 74)
      }
    }.padding(22)
  }
}
struct SettingsView: View {
  @EnvironmentObject var vm: ImageStudioViewModel
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text("API 设置").font(.title2.bold())
      Text("支持 HTTPS、Bearer API Key 和 OpenAI 兼容图像接口。")
        .foregroundStyle(.secondary)
      TextField("HTTPS Base URL，例如 https://example.com/v1", text: $vm.address).onChange(
        of: vm.address
      ) { _, _ in
        vm.draft = ""
        vm.status = ""
      }
      TextField("模型 ID（手动填写可跳过模型列表请求）", text: $vm.custom)
      SecureField("API Key", text: $vm.draft)
      Button(vm.custom.isEmpty ? "验证并获取模型" : "保存设置") {
        Task {
          do {
            try await vm.connect(vm.draft.trimmingCharacters(in: .whitespacesAndNewlines))
            vm.draft = ""
            vm.status = "已保存，当前有 \(vm.models.count) 个模型"
          } catch { vm.status = error.localizedDescription }
        }
      }.disabled(vm.draft.isEmpty || vm.address.isEmpty || vm.connecting)
      Text(vm.status).foregroundStyle(.secondary)
    }.padding(24).frame(width: 480).onDisappear { vm.draft = "" }
  }
}
