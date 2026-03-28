# app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Local API configuration

The app reads the backend URL from the `API_BASE_URL` dart define.

- Web and desktop default to `http://localhost:3000`
- Android probes `http://10.0.2.2:3000`, `http://10.0.3.2:3000`, then `http://localhost:3000`

Example:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000
```

On Windows, you can also launch Android with the current LAN IP automatically:

```powershell
.\run_android_local.ps1 -Device emulator-5554
```

Or with Command Prompt:

```bat
run_android_local.cmd -Device emulator-5554
```

If you omit `-Device`, the launcher will:

- use the only connected Android emulator/device automatically
- show a numbered picker when multiple Android targets are connected

If the backend is running on your Windows machine and the client is outside that host OS
(Android emulator, physical phone, another machine), the backend must listen on `0.0.0.0`
or the machine's LAN IP instead of only `localhost`.
