# Binaural

This project was generated using [Angular CLI](https://github.com/angular/angular-cli) version 21.2.12.

## Development server

To start a local development server, run:

```bash
ng serve
```

Once the server is running, open your browser and navigate to `http://localhost:4200/`. The application will automatically reload whenever you modify any of the source files.

## Code scaffolding

Angular CLI includes powerful code scaffolding tools. To generate a new component, run:

```bash
ng generate component component-name
```

For a complete list of available schematics (such as `components`, `directives`, or `pipes`), run:

```bash
ng generate --help
```

## Building

To build the project run:

```bash
ng build
```

This will compile your project and store the build artifacts in the `dist/` directory. By default, the production build optimizes your application for performance and speed.

## Deploying

Pushes to `main` build a container image (`ghcr.io/benjamindavidmoore/binural-ui`),
push it to GHCR, and bump the image tag in
[homelab-gitops](https://github.com/BenjaminDavidMoore/homelab-gitops)
(`binural/values.yaml`). Argo CD then rolls it out to the homelab cluster at
**https://ive-ben.cloud/binural**. See `.github/workflows/deploy.yml`.

The `/binural/` base href is baked in by the `Dockerfile`, not by `ng build`
itself, so a local build still serves from `/`. To try the image locally:

```bash
docker build -t binural-ui . && docker run --rm -p 8080:80 binural-ui
# then open http://localhost:8080/binural/
```

The workflow's last job needs a `GITOPS_PAT` repository secret (a PAT with
write access to homelab-gitops), and the `binural` namespace on the cluster
needs the usual `ghcr-pull` registry secret.

## iOS app (`ios/`)

The native app is the way to use this on an iPhone. It is SwiftUI + AVAudioEngine,
iOS 26+, built the same way as Tin and Repetition:

```bash
open ios/Binaural.xcodeproj
# or
cd ios
xcodebuild -project Binaural.xcodeproj -scheme Binaural -destination 'platform=iOS Simulator,name=iPhone 17' build
xcodebuild -project Binaural.xcodeproj -scheme Binaural -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Set your signing team on the `Binaural` target if it isn't picked up (bundle id
`com.benmoore.binaural`). No capabilities beyond the `audio` background mode,
which lives in `ios/Config/Binaural-Info.plist`.

Why native: the audio session is `.playback` with `.mixWithOthers`, so the tone
keeps rendering with the screen locked *and* plays under Apple Music or Spotify
instead of interrupting it. WebKit never combines those two (see below), which
is the wall the PWA hit. The "Other apps" card can flip to *solo*, which drops
`.mixWithOthers` in exchange for lock-screen Now Playing controls.

```
ios/Binaural/App      entry point
ios/Binaural/Audio    BinauralEngine (state + AVAudioEngine graph + session handling),
                      ToneSynth (additive L/R oscillators, band-limited), NoiseSynth,
                      MusicPlayer (AVPlayer streaming for the ambient albums), HarmonicTable
ios/Binaural/Models   waveform/mode types, presets, albums, FAQ + explainer copy (ported from src/)
ios/Binaural/Design   palette, cards, segmented control, buttons
ios/Binaural/Views    Root, Hero (L / beat / R), Ambient, Waveform, Other apps, sheets, visualizer
ios/BinauralTests     frequency rules, harmonic tables, presets (Swift Testing)
ios/Tools             make_icon.swift renders the app icon from the favicon design
```

The web app in `src/` is unchanged and still deploys to the homelab.

## iOS audio notes (web app)

Playback uses plain `<audio>` elements fed by pre-rendered WAV blobs (not a live
`AudioContext` graph), because WebKit suspends Web Audio when the PWA is
backgrounded but lets audio-only media elements keep going.

Whether the tone can play *alongside* another app's music is decided by the
iOS audio-session category, which a web page can only set through
`navigator.audioSession.type`. The "Other apps" card exposes that choice:

- **mix** (`ambient`): coexists with Apple Music / Spotify, but iOS pauses it
  when the screen locks or the app is backgrounded (it resumes on return), and
  it obeys the ring/silent switch.
- **solo** (`playback`): survives the lock screen with lock-screen controls,
  but is exclusive — another app starting audio interrupts it.

WebKit never combines `playback` with `MixWithOthers`, so there is no mode that
does both.

## Running unit tests

To execute unit tests with the [Vitest](https://vitest.dev/) test runner, use the following command:

```bash
ng test
```

## Running end-to-end tests

For end-to-end (e2e) testing, run:

```bash
ng e2e
```

Angular CLI does not come with an end-to-end testing framework by default. You can choose one that suits your needs.

## Additional Resources

For more information on using the Angular CLI, including detailed command references, visit the [Angular CLI Overview and Command Reference](https://angular.dev/tools/cli) page.
