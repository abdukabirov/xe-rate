<!-- markdownlint-disable MD033 -->
<h1 align="center">XE-Rate</h1>

<p align="center">Follow the top 100 cryptocurrency markets, browse currency rates and convert between currencies on Android and iOS.</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/-Flutter-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" />
  <img alt="Dart" src="https://img.shields.io/badge/-Dart-0175C2?style=flat-square&amp;logo=dart&amp;logoColor=white" />
  <img alt="Platforms" src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS-3DDC84?style=flat-square" />
  <a href="https://github.com/abdukabirov/xe-rate/actions/workflows/release.yml"><img alt="Release" src="https://github.com/abdukabirov/xe-rate/actions/workflows/release.yml/badge.svg" /></a>
</p>

<p align="center">
  <strong>Version 1.0.2</strong>
  &nbsp;|&nbsp;
  <a href="https://github.com/abdukabirov/xe-rate/releases/latest">Latest Release</a>
  &nbsp;|&nbsp;
  <a href="CHANGELOG.md">Changelog</a>
</p>

<!-- markdownlint-enable MD033 -->

## Quick start

Install [Flutter 3.44.0](https://docs.flutter.dev/get-started/install) (Dart 3.12),
the version used by CI. Start an Android emulator or an iOS simulator, then run:

```sh
git clone https://github.com/abdukabirov/xe-rate.git
cd xe-rate
flutter pub get --enforce-lockfile
flutter run
```

## Usage

| Tab | What it does | Data source |
| --- | --- | --- |
| Crypto | Shows the top 100 coins by market cap, with prices and 24-hour changes. | [CoinGecko](https://www.coingecko.com/en/api) |
| Currency | Shows exchange rates against GBP with mapped country or region flags. | [ExchangeRate-API Open Access](https://www.exchangerate-api.com/docs/free) and [FlagCDN](https://flagcdn.com) |
| Exchange | Converts an amount between selected currencies. A local API key is required. | [ExchangeRate-API](https://www.exchangerate-api.com/docs/pair-conversion-requests) |

Use the side menu to switch between light and dark themes.

## Screenshots

| Crypto | Currency | Exchange |
| --- | --- | --- |
| <a href="screenshots/crypto.png"><img src="screenshots/crypto.png" alt="Crypto screen — open full size" width="170" /></a> | <a href="screenshots/currency.png"><img src="screenshots/currency.png" alt="Currency screen — open full size" width="170" /></a> | <a href="screenshots/exchange.png"><img src="screenshots/exchange.png" alt="Exchange screen — open full size" width="170" /></a> |

## Configuration

| Setting | Required for | Default |
| --- | --- | --- |
| `EXCHANGE_RATE_API_KEY` | Exchange tab | Unset |

Crypto and Currency work without a key. To enable Exchange locally, pass
your development key at launch:

```sh
flutter run --dart-define-from-file=/path/outside/xe-rate/exchange.local.json
```

Store your development key under `EXCHANGE_RATE_API_KEY` in that local JSON
object. Pass the same option to `flutter build apk` for a local test build.
Rebuild and reinstall after changing the key. Hot reload keeps the existing
configuration. The public release workflow builds without this optional key.

Dart defines are embedded in client builds and can be extracted. Use
provider-side restrictions and quotas where supported. If a key must remain
private, keep it on a rate-limited backend proxy.

## Development

```sh
flutter analyze --no-pub --no-fatal-infos
flutter test --no-pub
```

See [Contributing](CONTRIBUTING.md) for local setup, commit policy and the
Draft-to-Rebase workflow. See [Development tooling](tool/README.md) for
platform builds, release tests and release recovery. Report vulnerabilities
through the process in [Security](SECURITY.md).

### Project structure

```text
lib/api/             API clients and data models
lib/crypto/          Crypto tab
lib/currency/        Currency rates tab
lib/exchange/        Conversion form and side menu
lib/router/          Bottom navigation
lib/theme/           Light and dark themes
test/                Flutter tests
tool/release/        Commit checks and release tooling
.github/workflows/   CI and release workflows
```

## Distribution

Android CI builds use debug signing for verification. For a distributable
Android build, set `XE_RATE_ANDROID_KEY_PROPERTIES` to a private properties
file containing `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.
`storeFile` can be absolute or relative to that properties file. Keep the
properties file and keystore outside the repository, then run
`flutter build appbundle --release` or `flutter build apk --release`.

Before a first store submission, choose the final Android application ID
and iOS bundle ID in your developer accounts. For iOS distribution, configure
the corresponding Apple team and provisioning in Xcode and build an IPA on
macOS. GitHub Releases can include a signed Android APK produced by the
[release workflow](tool/README.md#signed-android-apk).

## License

Licensed under the [MIT License](LICENSE).
