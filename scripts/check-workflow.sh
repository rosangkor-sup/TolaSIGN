#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
root="$(pwd)"
test_dir="$(mktemp -d "$root/build/workflow-test.XXXXXX")"
trap 'rm -rf -- "$test_dir"' EXIT
mkdir "$test_dir/Sources"
cp TolaSIGN/Models/{ImportedApp,SigningCertificate,SigningOptions}.swift "$test_dir/Sources/"
cp TolaSIGN/Services/{AppPaths,IPAInspector,InstallManifest,TolaSIGNError}.swift "$test_dir/Sources/"
cp scripts/WorkflowSmokeTest.swift "$test_dir/Sources/"

cat > "$test_dir/Package.swift" <<'SWIFT'
// swift-tools-version: 5.9
import Foundation
import PackageDescription

let zipFoundation = ProcessInfo.processInfo.environment["TOLASIGN_TEST_ZIP_FOUNDATION"]!
let package = Package(
    name: "TolaSIGNWorkflow",
    platforms: [.macOS(.v12)],
    dependencies: [.package(path: zipFoundation)],
    targets: [
        .executableTarget(
            name: "WorkflowSmokeTest",
            dependencies: [.product(name: "ZIPFoundation", package: "ZIPFoundation")],
            path: "Sources"
        )
    ]
)
SWIFT

TOLASIGN_TEST_ZIP_FOUNDATION="$root/build/SourcePackages/checkouts/ZIPFoundation" \
  swift run --package-path "$test_dir" WorkflowSmokeTest "$root/TolaSIGN-unsigned.ipa" "$test_dir"
