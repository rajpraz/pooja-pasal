# CI/CD

| Trigger | Workflow | Result |
|---|---|---|
| Push to `main` | `apk.yml` | analyze + test, then an APK (artifact) |
| Push a tag `v1.2.3` | `release.yml` | Android `.aab`, iOS `.ipa` (sent to TestFlight), GitHub release |

## Build numbers: `max(manual, last + 1)`
`.github/scripts/build_number.sh` — manual = the `+N` in `pubspec.yaml`
(`version: 1.0.0+N`), last = highest `build/N` tag. A `build/N` tag is added
after every good build (main or release). Raise `+N` to jump ahead; otherwise
it grows by one. Test: `bash .github/scripts/build_number_test.sh`.
The version name comes from the tag (`v1.2.3` → 1.2.3); APKs use pubspec's.

## Release a version
```bash
git tag v1.0.1 && git push origin v1.0.1
```

## Secrets (repo → Settings → Secrets and variables → Actions)
Android (APK is debug-signed without them; the bundle needs them):
`ANDROID_KEYSTORE_BASE64` (`base64 -i your.jks | pbcopy`),
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.

iOS (Apple Developer account, $99/year):
`IOS_CERTIFICATE_P12_BASE64` + `IOS_CERTIFICATE_PASSWORD` (Apple Distribution
certificate), `IOS_PROVISIONING_PROFILE_BASE64` (App Store profile for
`com.intopros.poojapasal`), `IOS_TEAM_ID`, and an App Store Connect API key:
`APPSTORE_KEY_ID`, `APPSTORE_ISSUER_ID`, `APPSTORE_KEY_P8_BASE64`.
