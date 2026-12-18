// swift-tools-version: 6.0
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "MokshaPatam",
    platforms: [.iOS("18.0")],
    products: [
        .iOSApplication(
            name: "MokshaPatam",
            targets: ["AppModule"],
            bundleIdentifier: "com.navthings.mokshapatam",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .leaf),
            accentColor: .presetColor(.orange),
            supportedDeviceFamilies: [.pad, .mac],
            supportedInterfaceOrientations: [.landscapeLeft, .landscapeRight],
            capabilities: [.camera(purposeString: "to put the board on your table")]
        )
    ],
    targets: [
        .executableTarget(name: "AppModule", path: ".", resources: [.process("Resources")])
    ]
)
