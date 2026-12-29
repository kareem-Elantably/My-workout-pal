# Fitness App (Flutter)

One app for trainees, coaches and admins, backed by the Supabase project in
`../supabase`. Arabic (right-to-left) and English.

> "Fitness App" and `com.myworkoutpal.fitnessapp` are placeholders until the
> final name is chosen. See "Renaming" below.

## Run it

```bash
flutter pub get          # also generates the translations
flutter run              # on a connected phone or emulator
flutter test
flutter analyze
```

The app connects to the Supabase project by default. To use a different
project:

```bash
flutter run --dart-define=SUPABASE_URL=https://<ref>.supabase.co \
            --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

**Email links** (confirm sign-up, reset password) open the app. Supabase only
sends users to allowed addresses, so add this under **Authentication -> URL
Configuration -> Redirect URLs**:

```
com.myworkoutpal.fitnessapp://auth-callback
```

Only the **publishable** key belongs in the app; access is enforced by
row-level security. Never put the secret key or the database password here.

## iPhone (TestFlight)

`.github/workflows/ios-testflight.yml` builds the iPhone app on GitHub's Macs
and uploads it to TestFlight on every merge to `main` (or by hand: Actions ->
iOS TestFlight -> Run workflow). It skips itself until the four secrets below
exist. One-time setup:

1. **Apple Developer Program** ($99/year): developer.apple.com/programs.
2. **Register the app ID** (Certificates, Identifiers & Profiles ->
   Identifiers -> +, App IDs): bundle ID `com.myworkoutpal.fitnessapp`, and
   tick **Push Notifications**.
3. **Create the app** in App Store Connect (Apps -> + -> New App) with that
   bundle ID.
4. **API key**: App Store Connect -> Users and Access -> Integrations -> App
   Store Connect API -> Team Keys -> +, access **Admin** (it creates the
   signing certificate and profile). Download the `.p8` file (only possible
   once) and note the **Key ID** and the **Issuer ID** shown above the list.
5. **Certificate key**: one private key that the signing certificate is made
   from, so the same certificate is reused on every build. In a terminal
   (macOS, Linux, or Windows 10+):

   ```
   ssh-keygen -t rsa -b 2048 -m PEM -f ios_cert_key -q -N ""
   ```

   This makes `ios_cert_key` (the secret) and `ios_cert_key.pub` (not needed).
6. **GitHub secrets** (repository -> Settings -> Secrets and variables ->
   Actions -> New repository secret):

   | Secret | Value |
   |---|---|
   | `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID from step 4 |
   | `APP_STORE_CONNECT_KEY_ID` | Key ID from step 4 |
   | `APP_STORE_CONNECT_PRIVATE_KEY` | the whole `.p8` file, including the BEGIN/END lines |
   | `IOS_CERTIFICATE_PRIVATE_KEY` | the whole `ios_cert_key` file, including the BEGIN/END lines |

   Then delete the downloaded files from your computer, or keep them
   somewhere safe; they give access to your Apple account.
7. **Push notifications on iPhone**: Certificates, Identifiers & Profiles ->
   Keys -> +, tick Apple Push Notifications service, download the `.p8`, and
   upload it in Firebase -> Project settings -> Cloud Messaging -> Apple app
   configuration (with its Key ID and your Team ID).

**Testers.** A build appears in App Store Connect -> TestFlight about 10-30
minutes after the upload. Internal testers (up to 100 people added to your
App Store Connect team) can install it right away. For anyone else, create
an external group, add the build, and fill in Test Information (what to test,
a contact email, and a test account Apple can sign in with); the first build
of each version gets a short Apple beta review. Testers install Apple's
TestFlight app and open the invite or public link. Builds expire after 90
days. The version shown is `version:` in `pubspec.yaml`; the build number is
the workflow's run number.

## What's in the app

**Trainee** (tabs: Today, Plan, Progress, Chat, More)
- Today: the suggested workout day (or any other day, or rest), meals with
  the option eaten and a "did you change anything?" note, "all done", the
  streak, due check-ins. Arrows go back 7 days, the edit window.
- Workout logging: sets pre-filled from last time, +/- steppers (hold to
  repeat, step 1 or 2.5, tap the number to type it), kg or lb, one tap per
  set, rest timer, cardio by distance and time, a note on the workout.
- Plan (read-only), progress charts (weight, best set per exercise),
  check-ins with photos (private; female image rule), realtime text chat,
  notifications inbox, notification settings (all off, each push type,
  each phone reminder's time and on/off),
  meal converter, private notes, subscription days left, delete account.

**Coach** (tabs: Trainees, Chat, Library, Earnings, More)
- Trainees sorted by who needs attention; a trainee page with prev/next,
  chat, custom notification, overview and sign-up answers, plans, progress
  with compare and check-in schedules, private notes. Logs are day by day:
  a green tick on trained days, every set's weight and reps, the meals
  eaten (option and note), the workout note. Trained-today tick on the
  trainee list.
- Workout and nutrition editors. A version with logs is frozen; "new
  version" copies it from today. Templates: apply to a trainee, save as.
- Excel upload: template download, preview, error rows, names matched to
  the library ("did you mean...?" saves the spelling as an alias).
- Library: exercises (876 seeded), foods (76 seeded, units like "loaf"),
  barcode scan via Open Food Facts. Earnings by trainee for any range.

**Admin** (tabs: Applications, People, Subscriptions, More)
- Review sign-ups (answers, certificates, assign coaches, approve/reject).
- People with roles and coach load; assign or end coaches; send a
  notification to anyone. Subscriptions: record or edit payments, ending
  soon / active / ended. Earnings by coach.

**Everyone**: Arabic/English, push notifications (Firebase), email links
that open the app (confirm sign-up, reset password).

**Look and motion**: Cairo font (Arabic and Latin, bundled), rounded cards,
light and dark themes. Screens fade forward, tabs fade in, lists flow in,
ticks pop when a set or meal is logged, the streak counts up, the rest timer
is a ring, and finishing a workout or all of today's meals shows confetti.
All motion is skipped when the phone asks for reduced motion
(`core/motion.dart`).

Not yet: offline sync (PowerSync).

### Push notifications

Pushes are sent by the `send-push` Edge Function. It needs one secret:
**Supabase -> Edge Functions -> Secrets -> `FCM_SERVICE_ACCOUNT`** = the
whole JSON from **Firebase -> Project settings -> Service accounts ->
Generate new private key**. Firebase app IDs are in
`lib/core/firebase_options.dart`.

## Layout

```
lib/
  core/       env, models, Riverpod providers, shared UI
  data/       repositories, the only code that talks to Supabase
  router/     go_router setup; redirect.dart decides where each user belongs
  features/   auth, onboarding, home, admin screens
  l10n/       app_en.arb, app_ar.arb (generated code goes to l10n/gen)
  theme/      dark blue + one accent colour, light and dark
test/         routing rules, question fields, app flows with mocked repositories
```

## Renaming

Change these, then run `flutter clean`:

- the display name: `appName` in both `.arb` files, `android:label` in
  `android/app/src/main/AndroidManifest.xml`, `CFBundleDisplayName` in
  `ios/Runner/Info.plist`
- the app ID (same on both platforms): `applicationId` and `namespace` in
  `android/app/build.gradle.kts` (and the Kotlin package folder), and
  `PRODUCT_BUNDLE_IDENTIFIER` in `ios/Runner.xcodeproj/project.pbxproj`
- the email-link scheme, which follows the app ID: `Env.authCallback`, the
  intent filter in `AndroidManifest.xml`, `CFBundleURLSchemes` in
  `Info.plist`, and the redirect URL in Supabase (below)

Do this before setting up Firebase, which registers the app ID.
