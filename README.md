# Medi Car BD UI-aligned Flutter app boilerplate

Each mobile presentation project (`mcb-user-app` and `mcb-driver-app`) is bootstrapped from `mcb-app-boilerplate` and communicates strictly with its dedicated backend client through `mcb-api-gateway`. A mobile app owns the presentation state, local cache, device hardware integrations (GPS, push notifications, secure keystores) and real-time socket subscriptions required by exactly one persona. It must never call another client's route prefix directly; shared authentication flows are reached through `/api/v1/auth/*` on the gateway.

## Mobile UI-to-client mapping

| Presentation project | Dedicated backend client | Gateway prefix | Primary responsibility |
| --- | --- | --- | --- |
| `mcb-user-app` | `mcb-user-client` | `/api/v1/user` | Customer identity/profile, booking, live trip view, payment history and notifications |
| `mcb-driver-app` | `mcb-driver-client` | `/api/v1/driver` | Driver availability, assignments, trip actions, background location updates and SOS |

Web presentation projects (`mcb-dispatch-ui`, `mcb-dashboard-ui`, `mcb-org-ui`, `mcb-hrm-ui`, `mcb-billing-ui`) are derived from `mcb-ui-boilerplate` instead of this repository.

## Shared backend dependencies

- `mcb-api-gateway` - single edge entry point for REST proxying, rate limits, `x-correlation-id` propagation and WebSocket (`ws: true`) upgrades
- `mcb-auth-service` - sign-in, OTP verification, session management, JWT issuance and token rotation (`/api/v1/auth/*`)
- `mcb-notification` - dispatches FCM push and SMS notifications triggered by domain events over Kafka

## Architecture and module layout

The Flutter project enforces Clean Architecture with a feature-first module layout. Domain entities and use cases have zero dependencies on Flutter widgets, HTTP clients or local storage plugins.

| Layer / Directory | Meaning | Examples |
| --- | --- | --- |
| `lib/core/config` | Environment validation and runtime flavor configuration | `env_config.dart`, `app_flavor.dart` |
| `lib/core/network` | Dio REST client, interceptors and Socket.IO manager | `api_client.dart`, `auth_interceptor.dart`, `socket_service.dart` |
| `lib/core/services` | Hardware-backed token storage, session manager, geolocator and tenant-scoped cache | `secure_storage_service.dart`, `session_manager.dart`, `local_cache_service.dart`, `location_service.dart` |
| `lib/core/theme` | Material 3 brand tokens and light/dark themes | `app_theme.dart`, `app_colors.dart` |
| `lib/features/<name>/data` | DTOs, remote/local data sources and repository implementations | `auth_remote_data_source.dart`, `auth_user_model.dart` |
| `lib/features/<name>/domain` | Pure Dart entities, repository contracts and use cases | `auth_user.dart`, `auth_repository.dart` |
| `lib/features/<name>/presentation` | State controllers/notifiers, screens and feature-scoped widgets | `login_screen.dart`, `auth_controller.dart` |

Cross-feature imports between presentation or data layers are prohibited; shared state is exposed exclusively through `lib/core/` or domain contracts.

## Bootstrapping and running the app

Clone or generate a new repository from this template, rename the bundle identifier for the target persona, and supply the runtime configuration.

```bash
cp .env.example .env        # fill in APP_ROLE, GATEWAY_BASE_URL, GATEWAY_WS_URL, CLIENT_API_PREFIX
flutter pub get
```

There is deliberately no hardcoded fallback URL in Dart code: the app refuses to boot if `GATEWAY_BASE_URL`, `GATEWAY_WS_URL` or `CLIENT_API_PREFIX` is missing from the environment configuration.

Rename the package identifier before building `mcb-user-app` or `mcb-driver-app`:

```bash
dart run change_app_package_name:main com.medicarbd.user
```

When testing against a local `mcb-infra` Docker Compose stack, point `GATEWAY_BASE_URL` to the host loopback (`http://10.0.2.2:8000` on Android emulators, `http://localhost:8000` on iOS simulators) and `GATEWAY_WS_URL` to the matching WebSocket endpoint (`ws://10.0.2.2:8000` or `ws://localhost:8000`), then pass configuration via `--dart-define-from-file`:

```bash
flutter run --dart-define-from-file=.env
```

Android debug builds allow cleartext traffic for these local endpoints; release builds keep Android's secure default and require `https://` / `wss://` URLs. The template already declares the `INTERNET` and foreground location permissions on Android plus `NSLocationWhenInUseUsageDescription` on iOS so the bundled `GeolocatorLocationService` works out of the box. Add background-location permissions only in the driver persona.

Production release artifacts are compiled with obfuscation and split debug symbols:

```bash
flutter build appbundle --release \
  --dart-define-from-file=.env \
  --obfuscate --split-debug-info=build/app/outputs/symbols

# Side-loadable APK (uses the debug signing config declared in build.gradle.kts)
flutter build apk --release \
  --dart-define-from-file=.env \
  --obfuscate --split-debug-info=build/app/outputs/symbols
```

## `mcb-user-app` versus `mcb-driver-app`

Although both mobile apps originate from `mcb-app-boilerplate`, they must remain separate binaries and repositories. They operate under different OS permission models, battery constraints and RBAC roles.

| Concern | `mcb-user-app` | `mcb-driver-app` |
| --- | --- | --- |
| Target caller role | `USER` | `DRIVER` |
| Dedicated upstream client | `mcb-user-client` (`/api/v1/user/*`) | `mcb-driver-client` (`/api/v1/driver/*`) |
| Registration flow | Self-registration via public `POST /api/v1/auth/register` | Provisioned by `ORG_ADMIN` or `HR_MANAGER` via `POST /api/v1/auth/user` |
| Location tracking | Foreground-only while selecting pickup or viewing active trip | Foreground service + background isolate streaming GPS telemetry |
| Socket.IO channels | Subscribes to trip status, driver ETA and invoice events | Publishes live coordinates, receives dispatch offers and triggers SOS |
| Wake-lock and battery profile | Standard mobile lifecycle; suspends in background | Persistent notification and wake-lock while availability is online |

## Gateway-aligned network and WebSocket implementation

The mobile network stack is designed around `mcb-api-gateway`'s exact proxy behavior. REST calls use `Dio` with a queued interceptor pipeline, and real-time streams use `socket_io_client` over the gateway's WebSocket upgrade path.

| Capability | Implementation |
| --- | --- |
| Base routing | Single `GATEWAY_BASE_URL`; client paths resolve under `CLIENT_API_PREFIX` (`/api/v1/user` or `/api/v1/driver`) |
| Token storage | `flutter_secure_storage` using Android EncryptedSharedPreferences/Keystore and iOS Keychain |
| Token refresh | `QueuedInterceptorsWrapper` catches `401`, locks the queue, calls `POST /api/v1/auth/refresh` and retries |
| Correlation IDs | Generates a v4 UUID in `x-correlation-id` per outgoing request and Socket.IO handshake for distributed tracing |
| WebSockets | `socket_io_client` forced to `['websocket']` transport so `mcb-api-gateway`'s `upgrade` handler proxies cleanly |
| Upstream failure handling | Maps gateway `502` (dead/slow upstream) and `503` (disabled route) to non-destructive retryable UI states |
| Rate-limit handling | Respects `429` responses and `Retry-After` headers without logging out the user |

Four client-side rules are worth recording, because violating any of them breaks gateway compatibility or security:

- **The app never sends custom identity or role headers.** `mcb-api-gateway` does not inject or trust headers like `x-user-role` or `x-tenant-id`. The mobile app sends only `Authorization: Bearer <token>`, which both the gateway and the upstream `-client` verify via `mcb-shared-auth`.
- **Content-Type headers are always explicit on mutation requests.** Because `mcb-api-gateway` never parses request bodies (to avoid draining the stream before `http-proxy-middleware` forwards it), the mobile client must send well-formed JSON payloads with explicit `Content-Type: application/json` headers on `POST`, `PUT` and `PATCH`.
- **Retries use exponential backoff with jitter.** Field apps operate on mobile networks behind carrier-grade NAT (CGNAT) where multiple callers share a public IP. Aggressive instant retries from a mobile client will trip the gateway's per-IP rate limiter for other users on the same carrier tower.
- **WebSocket connections authenticate on handshake and reconnect on token rotation.** When `AuthInterceptor` rotates an expired access token via `mcb-auth-service`, it pushes the new JWT to the active Socket.IO instance so subsequent reconnections do not fail gateway validation.

### Known security consideration on the client

Because `mcb-shared-auth` currently verifies JWT signature and expiry without checking `audience` or `issuer`, the mobile client must still validate the decoded JWT `role` claim locally before mounting role-specific navigation trees. If a `DRIVER` account signs into `mcb-user-app` (or vice versa), the client-side auth guard immediately revokes the local session and clears secure storage rather than waiting for upstream `403` rejections.

## RBAC and tenant scoping on mobile

Public sign-up inside `mcb-user-app` only ever creates a plain `USER`. Drivers cannot self-register from `mcb-driver-app`; driver accounts are provisioned within a tenant by `ORG_ADMIN` or `HR_MANAGER` and sign in using issued credentials or OTP.

Upon authentication, the mobile client decodes the non-sensitive payload of the JWT (`sub`, `role`, `tenantId`) to scope local cache entries by `tenantId` and user ID. All local cache entries are wiped on sign-out or tenant switch to prevent cross-account data leakage on shared field devices.

## Implemented reference structure

This repository is the working Flutter template for both mobile apps. It compiles, analyzes cleanly (`flutter analyze` reports no issues) and ships unit + widget tests.

```text
lib/
  main.dart                     # Loads EnvConfig; renders BootErrorApp when invalid
  app/
    app_dependencies.dart       # Composition root (network, storage, auth, repositories)
    app_scope.dart              # InheritedWidget dependency access (of / read)
    auth_gate.dart              # Switches between Splash, Login and authenticated tree
    boot_error_app.dart         # Clear missing-config screen (no silent fallbacks)
    mcb_app.dart                # MaterialApp + theme wiring
  core/
    config/                     # EnvConfig, AppRole, AppFlavor
    error/                      # AppException + Dio error mapping
    network/                    # ApiClient, Auth + Retry interceptors, SocketService, endpoints
    services/                   # Secure storage, session manager, tenant-scoped cache, location
    theme/                      # AppColors, AppTheme
    utils/                      # JWT payload decoder, UUID v4 correlation IDs
  features/
    auth/                       # data / domain / presentation (password + register + OTP)
    home/                       # placeholder signed-in screen for new apps
  shared/widgets/               # AppTextField, feedback/empty/error/loading views
test/                           # env, JWT, auth role guard, models, widgets
```

Quick start:

```bash
cp .env.example .env
flutter pub get
flutter test
flutter run --dart-define-from-file=.env
```

Notes for maintainers:

- `EnvConfig` has no default URL/prefix. `main()` catches `EnvConfigException` and shows `BootErrorApp`.
- Material widgets are imported from `package:material_ui/material_ui.dart`; Flutter 3.47+ deprecates `package:flutter/material.dart`.
- `AuthRepositoryImpl` validates the decoded JWT `role`/`sub` against `APP_ROLE`; mismatches are rejected and local storage is cleared.
- `ApiClient` sends explicit JSON headers on mutations, adds a v4 `x-correlation-id`, retries transient/`502`/`503`/`429` with backoff+jitter and `Retry-After`, and runs a single queued `401` refresh.
- `SocketService` uses `['websocket']`, authenticates with `auth.token` and reconnects when the token rotates.
- `LocalCacheService` prefixes cache keys with `tenantId` + user id and is wiped on logout/tenant switch.
- Never add `x-user-role`, `x-tenant-id` or similar identity headers from the client.

## Creating a new persona app from this template

1. Copy the repository and change `name` in `pubspec.yaml`, the Android/iOS identifiers and display names.
2. Set `APP_ROLE`, `CLIENT_API_PREFIX`, `GATEWAY_BASE_URL` and `GATEWAY_WS_URL` in `.env`; `EnvConfig` rejects malformed URLs and wrong persona roles for a dedicated app.
3. Add a feature using the same three layers: `domain/entities` + `domain/repositories` (pure Dart), `data/models` + `data/datasources` + `data/repositories`, `presentation/controllers` + `presentation/screens`.
4. Keep screen composition in a shell widget (for example `lib/app/home_shell.dart`, which persona apps replace `HomeScreen` with); screens must not import another feature's presentation or data layer.
5. Register repositories in `lib/app/app_dependencies.dart`, subscribe to the persona's socket events and add model/role tests.

## Follow-ups (intentionally out of scope for the template)

- Push notifications (FCM) and deep links.
- Offline write queue beyond the gateway retry policy.
- iOS/Android release signing and store metadata.
