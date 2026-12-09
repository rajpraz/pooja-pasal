# Pooja Pasal — Flutter app

Multi-vendor pooja samagri marketplace for buyers, sellers and admins,
backed by the Laravel REST API in [`../pooja-pasal_backend`](../pooja-pasal_backend).

## Tech stack

- Flutter (Material 3), Dart null-safe
- State: **Riverpod** · Navigation: **GoRouter** (auth/role guards)
- Backend: **Laravel 13 + Sanctum** token auth, over `package:http`
- Payments: Khalti (`khalti_checkout_flutter`), eSewa (WebView form), Cash on Delivery
- Push: Firebase Cloud Messaging only — no other Firebase services are used

## Features

| Buyer | Seller | Admin |
|---|---|---|
| Browse, search, filter, festival collections | Add/edit products, photos, stock | Dashboard (orders, revenue, stock) |
| Cart, wishlist, saved addresses | Activate/deactivate products | Approve/reject seller applications |
| Checkout with coupons; Khalti, eSewa, COD | Fulfil orders, cancel, confirm cash | Manage users and roles |
| Track orders, retry payment, reorder | Sales dashboard, low-stock alerts | Categories, products, orders, reviews |
| Review delivered products | Pooja kits: ritual checklists built from own products | |
| Apply to become a seller | Shop profile and public storefront | |
| Pooja kits: untick what you have, add the rest | Orders sorted by puja date, "due soon" alerts | |
| Puja date and note to the shop at checkout | See how many buyers wait for a restock | |
| Shop storefronts; back-in-stock alerts | Own delivery fee, free-delivery limit, store pickup | Seller payouts: balances and payment records |
| Store pickup; kit bundle discounts | Own coupons and kit discounts | |
| Nepali or English; Bikram Sambat dates | Counter (walk-in) sales that update stock | |
| Festival calendar and repeat orders | Payout statement, monthly report & bills | Festival calendar management |

The language switch is in the appearance sheet and profile settings. It covers
all buyer, seller and admin screens (`lib/core/l10n/`).
Write new UI text as `tr('English text', [values])` and add the Nepali to
`lib/core/l10n/ne_strings.dart`; `translations_test.dart` fails if one is
missing. Text typed by shops (product names, descriptions) shows as entered.

## Project structure

```
lib/
  app/        # App widget, GoRouter config + guards, theme
  core/
    network/  # ApiClient (HTTP, error mapping, live `watch` streams), TokenStore, uploads
    services/ # push notifications
    constants/# API base URL, Khalti public key
  features/   # one folder per feature: data / domain / presentation
test/         # unit tests (HTTP mocked) + opt-in live-API contract test
```

Every feature keeps the same shape: a `data/datasources` class that calls
the API through `ApiClient`, a repository interface in `domain/`, and
Riverpod providers/controllers in `presentation/`. Screens never call the
API directly. Lists are streams: `ApiClient.watch` re-fetches when a related
write happens in the app (`notifyChanged`) and polls where other people
change the data (orders, notifications).

## Getting started

1. Start the API (see `../pooja-pasal_backend/README.md`):
   ```bash
   cd ../pooja-pasal_backend
   composer install && cp .env.example .env && php artisan key:generate
   touch database/database.sqlite && php artisan migrate --seed && php artisan storage:link
   php artisan serve --port=8001   # http://127.0.0.1:8001
   ```
2. Run the app:
   ```bash
   flutter pub get
   flutter run
   ```
   Builds talk to the hosted API, `https://pooja-pasal-api.onrender.com/api`,
   by default. To use the local backend from step 1 instead, pass `local`
   (iOS simulator and desktop use `127.0.0.1:8001`, the Android emulator
   `10.0.2.2:8001`); for anything else pass the full URL:
   ```bash
   flutter run --dart-define=API_BASE_URL=local
   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8001/api   # serve with --host=0.0.0.0
   ```
   Release builds need an **https** URL; only debug builds allow plain HTTP.

Seeded accounts (development only), password `password123`:
`admin@poojapasal.test`, `seller@poojapasal.test`, `buyer@poojapasal.test`,
`applicant@poojapasal.test` (buyer with a pending seller application).

## Configuration

| What | Where |
|---|---|
| API URL | `--dart-define=API_BASE_URL=…` (`lib/core/constants/api_config.dart`) |
| Khalti public key | `lib/core/constants/khalti_config.dart` — a `test_` key uses the sandbox; the secret key lives only on the server |
| Fallback delivery fee | `lib/features/cart/domain/pricing_service.dart` — shown only until the API's quote arrives |
| Push | `lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`; server side needs `FCM_CREDENTIALS` |

The app ID is `com.intopros.poojapasal` on Android (`applicationId`/`namespace`
in `android/app/build.gradle`) and iOS (`PRODUCT_BUNDLE_IDENTIFIER`). The
Firebase apps (push) must be registered under the same ID: add it in the
Firebase console, then re-run `flutterfire configure` to regenerate
`lib/firebase_options.dart`, `android/app/google-services.json` and
`ios/Runner/GoogleService-Info.plist`.

## Android release signing

Play Store builds must be signed with your own upload key. Create it once
and back up the `.jks` file and its passwords somewhere safe — losing them
means you can't ship updates under the same key:

```bash
keytool -genkey -v -keystore ~/pooja-pasal-upload.jks -keyalg RSA \
  -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties` (git-ignored, never commit it):

```properties
storePassword=<store password>
keyPassword=<key password>
keyAlias=upload
storeFile=/Users/<you>/pooja-pasal-upload.jks
```

`flutter build appbundle` then signs with it. Without `key.properties`,
release builds fall back to the debug key, which Play rejects.

## Code quality

`analysis_options.yaml` turns on the analyzer's strict modes
(`strict-casts`, `strict-inference`, `strict-raw-types`) and extra lints
that catch real bugs (`unawaited_futures`, `avoid_dynamic_calls`,
`cancel_subscriptions`, `close_sinks`, …). Keep `flutter analyze` at zero
issues. API JSON is read through `JsonRead` (`core/network/json_reader.dart`),
so bad data from the server becomes a default instead of a crash.

## Tests

```bash
flutter analyze
flutter test                       # unit + widget tests, no network
# Contract test against a live API on a throwaway, freshly seeded database:
API_E2E_BASE_URL=http://127.0.0.1:8000/api flutter test test/e2e
```

- `test/core` — networking (`ApiClient`, error mapping, live streams), JSON
  reading, responsive layout, product artwork.
- `test/features` — data sources against a mocked HTTP API; checkout
  (place COD order, coupons, refusals) and seller orders as widget tests
  with fake repositories (`test/support/fakes.dart`); product card; totals.
- `test/app` — routing rules (including account switching) and the theme
  setting.
- `test/e2e` — buyer → seller → admin against a running API: browse, cart,
  coupon, checkout, fulfilment, return, refund, reviews, notifications,
  pickup, shop coupons, counter sales and payouts.
