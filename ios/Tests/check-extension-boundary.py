#!/usr/bin/env python3
"""Linux regression gate for WM-iOS's checked-in permission boundary.

This checks declarations and known API entry points, not runtime network traffic,
signed entitlements, or dynamically introduced third-party code.
"""
import plistlib
import re
from pathlib import Path
import sys


def check(root):
    errors = []
    app = plistlib.loads((root / "App/Info.plist").read_bytes())
    keyboard = plistlib.loads((root / "Keyboard/Info.plist").read_bytes())
    extension = keyboard.get("NSExtension", {})
    if extension.get("NSExtensionPointIdentifier") != "com.apple.keyboard-service":
        errors.append("The keyboard extension point changed")
    if extension.get("NSExtensionAttributes", {}).get("RequestsOpenAccess") is not False:
        errors.append("RequestsOpenAccess must be explicitly false")
    for label, info in (("App", app), ("Keyboard", keyboard)):
        for key in ("NSAppTransportSecurity", "NSMicrophoneUsageDescription", "NSCameraUsageDescription",
                    "NSLocationWhenInUseUsageDescription", "NSLocationAlwaysAndWhenInUseUsageDescription",
                    "NSPhotoLibraryUsageDescription", "NSPhotoLibraryAddUsageDescription",
                    "NSSpeechRecognitionUsageDescription", "NSLocalNetworkUsageDescription"):
            if key in info:
                errors.append(f"{label}: review newly declared {key}")
    for manifest in root.rglob("*.entitlements"):
        errors.append(f"{manifest.relative_to(root)}: entitlements require separate review")
    configs = [root / "project.yml", *root.rglob("*.xcconfig")]
    for config in configs:
        if re.search(r"\bCODE_SIGN_ENTITLEMENTS\b", config.read_text()):
            errors.append(f"{config.relative_to(root)}: entitlement configuration requires review")
    known_api = re.compile(r"\b(?:UIPasteboard|URLSession|NSURLConnection|NWConnection|NWListener|"
                           r"CLLocationManager|AVCaptureSession|SFSpeechRecognizer|PHPhotoLibrary)\b"
                           r"|\b(?:suiteName|forSecurityApplicationGroupIdentifier)\s*:")
    for folder in ("App", "Keyboard"):
        for source in (root / folder).rglob("*.swift"):
            for i, line in enumerate(source.read_text().splitlines(), 1):
                if known_api.search(line.partition("//")[0]):
                    errors.append(f"{source.relative_to(root)}:{i}: sensitive API requires separate review")
    return errors


if __name__ == "__main__":
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
    issues = check(root)
    if issues:
        raise SystemExit("\n".join(issues))
    print("WM-iOS permissions: explicit no Full Access; checked declarations and API entry points")
