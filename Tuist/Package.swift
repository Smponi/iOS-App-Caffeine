// swift-tools-version: 6.0
import PackageDescription

#if TUIST
    import struct ProjectDescription.PackageSettings

    let packageSettings = PackageSettings(productTypes: [:])
#endif

// Beanline has no third-party dependencies (REDESIGN § 9: no third-party SDKs).
let package = Package(
    name: "Beanline",
    dependencies: []
)
