# c2c_kit_example

Local harness for `c2c_kit_flutter`. Depends on the kit via `path: ../`, so edits under the package `lib/` are what this app runs.

```bash
cd example
flutter run
```

## Why kit `lib/` changes may not show up

1. **Hot reload is not enough** for most package changes. Do a **hot restart** (`R` in the terminal) or stop and `flutter run` again.
2. Product apps (ppm, maintenance, …) usually pin a **git tag**, not this path. They only see published kit commits after bumping `ref` and `flutter pub get`.
3. Web: changes to `web/index.html` / `bundle.js` need a **full stop/start**, not hot restart.

## Harness flow

1. **App picker** — choose ProMan (`ppm`), Handwerker (`maintenance`), or C2C Authenticator.
2. **App screen** — buttons open the same kit widgets hosts use:
   - `C2cLoginScreen` / `C2cSignUpScreen` / `C2cForgotPasswordScreen`
   - Privacy / Terms
   - After sign-in: `showC2cPasskeySettings`, `showC2cTwoFaSetup`
3. Toggle **EN / DE** on the harness app bar to preview kit copy.

Each open passes the selected `C2cApp` (and thus `Application-ID`) so branding and API headers match that product.

Passkey create/sign-in work in Chrome when `web/index.html` loads `bundle.js` before Flutter. The browser only completes the ceremony on the relying-party domain; `localhost` can show the controls and then refuse the prompt.
