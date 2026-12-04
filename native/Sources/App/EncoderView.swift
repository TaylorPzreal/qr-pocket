import QRPocketCore
import SwiftUI

struct EncoderView: View {
    @ObservedObject var model: AppModel

    private var output: String? { try? model.encoderOutput.get() }
    private var conversionError: String? {
        if case .failure(let error) = model.encoderOutput { return error.localizedDescription }
        return nil
    }
    private var canApply: Bool {
        guard let output, !model.loadFailed else { return false }
        return (try? QRRecord.validateContent(output)) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("URL 编码 / 解码", systemImage: "curlybraces")
                .font(.system(size: 16, weight: .semibold)).foregroundStyle(PocketStyle.accent)
            Text("独立工具 · 切换二维码时保留输入")
                .font(.caption).foregroundStyle(.secondary)
            Picker("转换方式", selection: $model.encoderMode) {
                Text("编码").tag(URIConversionMode.encode)
                Text("解码").tag(URIConversionMode.decode)
            }.pickerStyle(.segmented).accessibilityLabel("URL 转换方式")
            Text(model.encoderMode.functionName)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
            HStack {
                Text(model.encoderMode == .encode ? "原始 URL / 文字" : "已编码的 URL / 文字").font(.headline)
                Spacer()
                Button("清空") { model.encoderInput = "" }.disabled(model.encoderInput.isEmpty)
            }
            TextEditor(text: $model.encoderInput)
                .font(.system(size: 12, design: .monospaced)).scrollContentBackground(.hidden)
                .padding(8).frame(height: 120)
                .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(.primary.opacity(0.09)))
                .accessibilityLabel("URL 转换输入")
            Image(systemName: "arrow.down").foregroundStyle(PocketStyle.accent).frame(maxWidth: .infinity)
            HStack {
                Text(model.encoderMode == .encode ? "编码结果" : "解码结果").font(.headline)
                Spacer()
                if let output { Text("\(output.utf8.count) 字节").font(.caption).foregroundStyle(.secondary) }
            }
            ScrollView {
                Text(output.flatMap { $0.isEmpty ? nil : $0 } ?? "转换后的内容将实时显示在这里")
                    .font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
                    .foregroundStyle(output?.isEmpty == false ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity, alignment: .topLeading).padding(12)
            }.frame(height: 120).background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityLabel("URL 转换结果")
            if let conversionError {
                Text(conversionError).font(.caption).foregroundStyle(.red)
            }
            Button { if let output { model.copyText(output) } } label: {
                Label("复制结果", systemImage: "doc.on.doc").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).disabled(output?.isEmpty != false)
            Button { model.applyConvertedContent() } label: {
                Label("应用到当前二维码内容", systemImage: "qrcode").frame(maxWidth: .infinity)
            }.buttonStyle(.bordered).disabled(!canApply)
            if let output, output.utf8.count > 2_000 {
                Text("结果超过 2,000 UTF-8 字节，仍可复制，但不能应用到二维码。")
                    .font(.caption).foregroundStyle(.orange)
            }
            Text(model.encoderMode == .encode
                 ? "按 UTF-8 编码，空格转为 %20；完整 URL 的 : / ? & = 也会编码，已有 % 转为 %25。"
                 : "按 UTF-8 解码 %XX，保留 +；不完整的百分号编码或无效的 UTF-8 会报错。")
                .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
            Text("只有点击“应用”才会替换当前草稿内容；保存后才能在菜单栏复用。")
                .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
