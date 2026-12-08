import SwiftUI
import AVFoundation

struct AddAccountView: View {
    @Environment(\.dismiss) private var dismiss
    var vault: VaultStore
    @State private var manual = false
    @State private var issuer = ""
    @State private var name = ""
    @State private var secret = ""
    @State private var algorithm: OTPAccount.Algorithm = .sha1
    @State private var digits = 6
    @State private var period = 30
    @State private var error: String?
    @State private var scanned = false
    @State private var cameraReady = false
    @State private var cameraUnavailable = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(scanned ? "Ready to connect." : "Add a little security.")
                            .font(.system(size: 30, weight: .bold, design: .rounded)).tracking(-0.7)
                        Text(scanned ? "Check the details below, then add this account to your vault." : "Open two-factor authentication in your account’s security settings to get started.")
                            .font(.subheadline).foregroundStyle(.secondary).lineSpacing(4)
                    }
                    Picker("Setup method", selection: $manual) { Text("Scan QR code").tag(false); Text("Enter setup key").tag(true) }.pickerStyle(.segmented)
                    if manual {
                        FormField(title: "Service") { TextField("e.g. Google, Microsoft, GitHub", text: $issuer).textContentType(.organizationName) }
                        FormField(title: "Account name") { TextField("you@example.com", text: $name).textInputAutocapitalization(.never).autocorrectionDisabled() }
                        FormField(title: "Setup key") {
                            SecureField("Enter the key from your account", text: $secret).textInputAutocapitalization(.characters).autocorrectionDisabled()
                        }
                        DisclosureGroup("Advanced settings") {
                            VStack(spacing: 18) {
                                Picker("Algorithm", selection: $algorithm) { ForEach(OTPAccount.Algorithm.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                                Picker("Code length", selection: $digits) { Text("6 digits").tag(6); Text("8 digits").tag(8) }
                                Stepper("Refresh every \(period) seconds", value: $period, in: 15...120)
                            }.padding(.top, 15).font(.subheadline)
                        }.padding(17).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 16))
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                        AlphaButton(title: "Add account", icon: "plus") { save() }
                            .disabled(issuer.trimmingCharacters(in: .whitespaces).isEmpty || name.trimmingCharacters(in: .whitespaces).isEmpty || secret.isEmpty)
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 28).fill(Color(red: 0.04, green: 0.12, blue: 0.12))
                            if cameraReady {
                                QRScannerView { result in receive(result) }.clipShape(RoundedRectangle(cornerRadius: 28))
                            }
                            if cameraUnavailable {
                                VStack(spacing: 17) {
                                    Image(systemName: "camera.fill").font(.largeTitle)
                                    Text("Camera unavailable").font(.headline)
                                    Text("Allow camera access in Settings, or enter a setup key below.").font(.subheadline).multilineTextAlignment(.center)
                                    Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) } }.buttonStyle(.borderedProminent)
                                }.foregroundStyle(.white).padding(30)
                            } else {
                                VStack(spacing: 22) {
                                    Image(systemName: "viewfinder").resizable().scaledToFit().frame(width: 200, height: 200).fontWeight(.ultraLight)
                                    Text("Place the QR code inside the frame").font(.caption.weight(.medium))
                                }.foregroundStyle(.white).allowsHitTesting(false)
                            }
                        }.frame(height: 340)
                        if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                        Button { manual = true; error = nil } label: {
                            Label("Enter a setup key instead", systemImage: "keyboard").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                        }.padding(.vertical, 5)
                        InlineNotice(text: "Scan the authenticator QR code shown by your service. A normal website QR code won’t add an account.", symbol: "qrcode")
                    }
                    Label("Your setup key stays in secure storage.", systemImage: "lock.shield").font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }.padding(24).frame(maxWidth: 550).frame(maxWidth: .infinity)
            }.background(Color.alphaCanvas).navigationTitle("Add account").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                .task { await requestCamera() }
        }.tint(.alphaTeal)
    }
    private func requestCamera() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: cameraReady = true
        case .notDetermined: cameraReady = await AVCaptureDevice.requestAccess(for: .video); cameraUnavailable = !cameraReady
        default: cameraUnavailable = true
        }
        if AVCaptureDevice.default(for: .video) == nil { cameraReady = false; cameraUnavailable = true }
    }
    private func receive(_ result: Result<String, Error>) {
        do {
            let raw = try result.get()
            let account = try OTPAccount.parse(raw)
            issuer = account.issuer; name = account.name; secret = account.secret
            algorithm = account.algorithm; digits = account.digits; period = account.period
            error = nil; scanned = true; manual = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch { self.error = error.localizedDescription }
    }
    private func save() {
        do {
            let key = OTPAccount.normalize(secret)
            guard let decoded = OTPAccount.decodeBase32(key), decoded.count >= 10 else {
                throw VaultError.message("Enter a valid Base32 setup key with at least 16 characters.")
            }
            try vault.add(OTPAccount(issuer: issuer.trimmingCharacters(in: .whitespacesAndNewlines),
                                     name: name.trimmingCharacters(in: .whitespacesAndNewlines), secret: key,
                                     algorithm: algorithm, digits: digits, period: period))
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

struct QRScannerView: UIViewControllerRepresentable {
    var onResult: (Result<String, Error>) -> Void
    func makeUIViewController(context: Context) -> QRScannerController {
        let controller = QRScannerController(); controller.onResult = onResult; return controller
    }
    func updateUIViewController(_ controller: QRScannerController, context: Context) { controller.onResult = onResult }
    static func dismantleUIViewController(_ controller: QRScannerController, coordinator: ()) { controller.stop() }
}

final class QRScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onResult: ((Result<String, Error>) -> Void)?
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "alpha.camera")
    private var preview: AVCaptureVideoPreviewLayer?
    private var lastValue: String?
    private var lastScan = Date.distantPast
    override func viewDidLoad() {
        super.viewDidLoad()
        let layer = AVCaptureVideoPreviewLayer(session: session); layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer); preview = layer
        queue.async { [self] in
            do {
                guard let device = AVCaptureDevice.default(for: .video) else { throw VaultError.message("No camera is available on this device. Enter a setup key instead.") }
                let input = try AVCaptureDeviceInput(device: device)
                let output = AVCaptureMetadataOutput()
                session.beginConfiguration()
                guard session.canAddInput(input), session.canAddOutput(output) else {
                    session.commitConfiguration(); throw VaultError.message("Couldn’t start the camera. Enter a setup key instead.")
                }
                session.addInput(input); session.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: .main); output.metadataObjectTypes = [.qr]
                session.commitConfiguration(); session.startRunning()
            } catch { DispatchQueue.main.async { self.onResult?(.failure(error)) } }
        }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview?.frame = view.bounds }
    func stop() { queue.async { self.session.stopRunning() } }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let value = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue,
              value != lastValue || Date().timeIntervalSince(lastScan) > 3 else { return }
        lastValue = value; lastScan = Date(); onResult?(.success(value))
    }
}
