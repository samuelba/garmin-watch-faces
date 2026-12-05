# Orbit

A Connect IQ watch face for the fēnix 6X Pro: hours stacked over minutes, two segmented gauges, a two-line header and seven data slots around the edge. Weather comes from MeteoSwiss (via Open-Meteo) inside Switzerland and from Garmin weather elsewhere.

## Build

Requirements: the Connect IQ SDK in `~/.Garmin/ConnectIQ` (with the `fenix6xpro` device downloaded through the SDK Manager), Java 17, and a developer key at `~/.Garmin/keys/developer_key.der`.

```sh
make build        # bin/Orbit.prg
make test         # unit tests in the simulator (start it first with make sim-start)
make sim          # run the face in the simulator
make export       # bin/Orbit.iq for a private beta upload
make dist         # bin/dist/Orbit-<version>.iq and Orbit-<version>-<device>.prg, as a release has them
```

On Fedora the simulator and SDK Manager need older libraries than the system ships, so they run in the Ubuntu 22.04 distrobox `ciq`:

```sh
distrobox enter ciq -- ~/.Garmin/ConnectIQ/SdkManager/bin/sdkmanager
make sim-start
```

## Install on the watch (no store needed)

Each [release](https://github.com/samuelba/garmin-watch-faces/releases) has two kinds of file:

- `Orbit-<version>-<device>.prg` (e.g. `-fenix6xpro.prg`): the face for one watch, to copy onto it yourself.
- `Orbit-<version>.iq`: the package for the Connect IQ store or a beta app in the [developer dashboard](https://apps.garmin.com/developer/dashboard).

Connect the watch over USB, unlock it, and copy the `.prg` into `GARMIN/Apps` on the watch's storage. On Linux, the MTP script copies it for you:

```sh
tools/install-mtp.sh ~/Downloads/Orbit-0.1.0-fenix6xpro.prg
make install      # or build bin/Orbit.prg from source and copy it
```

Unplug the watch and select **Orbit** under Watch Face.

## Customize

- **On the watch:** hold MENU on the watch face → Watch Face → Orbit → Customize. You can change the theme, every data slot, both gauges, every color, the hour/minute styles, dividers, minute ticks, live seconds/heart rate and the weather source.
- **On the phone:** sideloaded apps get no settings page in Garmin Connect. If you want one, upload `bin/Orbit.iq` as a beta app in the Connect IQ developer dashboard. Beta apps are visible only to your account.

Picking a single color switches the theme to *Custom* and keeps the other colors of the previous theme.

## Weather

| Where | Source | How often |
| --- | --- | --- |
| Inside Switzerland | MeteoSwiss ICON-CH1/CH2 via Open-Meteo (`meteoswiss_icon_seamless`) | Background fetch every 15/30/60 min while the phone is connected |
| Elsewhere, or if MeteoSwiss data is older than 6 h | Garmin weather (`Toybox.Weather`) | Whenever the phone syncs it |

MeteoSwiss values older than 2 h are drawn in the dim color.

The **Wind** field shows an arrow pointing where the wind blows to, the compass point it comes from and the speed in km/h (mph with statute units), e.g. `W 12`.

## Battery

- The face redraws once per minute in low power mode.
- Sensor history (Body Battery, stress, altitude, pressure) is read at most every 5 minutes.
- Weather is fetched in the background only while inside Switzerland.
- "Live seconds/HR" is off by default (switch to another face and back after changing it). When it's on, only the changed value is redrawn each second, and the face falls back to per-minute updates if the watch reports the power budget as exceeded.

## Regenerating assets

`tools/gen_settings.py` is the single source for fields, gauges, themes and colors. It writes `properties.xml`, `settings.xml`, the catalog strings and `source/settings/Catalog.mc`. `tools/gen_fonts.py` renders the bitmap fonts and the launcher icon.

```sh
make resources
make fonts
```

## CI and releases

CI builds the face and runs the unit tests in the simulator on every pull request and push to `main`. Releases are made by [release-please](https://github.com/googleapis/release-please) from [Conventional Commits](https://www.conventionalcommits.org): merging its release pull request tags `orbit-v<version>`, sets the version in `manifest.xml`, builds the `.iq` and `.prg` files with the developer key and publishes the release.

Repository settings it needs:

| Name | Kind | Value |
| --- | --- | --- |
| `GARMIN_USERNAME`, `GARMIN_PASSWORD` | secret | A Garmin account, to download device files. Accounts with two-step verification can't log in from CI. |
| `CIQ_AGREEMENT_HASH` | variable | The hash `connect-iq-sdk-manager agreement view` ([CLI](https://github.com/lindell/connect-iq-sdk-manager-cli)) prints after the SDK license agreement. |
| `CIQ_DEVELOPER_KEY` | secret | `base64 -w0 ~/.Garmin/keys/developer_key.der`. The store accepts updates only if they're signed with the key of the first upload. |
| `RELEASE_PLEASE_TOKEN` | secret, optional | A fine-grained PAT, so CI also runs on the release pull request. |

```sh
gh secret set GARMIN_USERNAME
gh secret set GARMIN_PASSWORD
gh variable set CIQ_AGREEMENT_HASH --body <hash>
base64 -w0 ~/.Garmin/keys/developer_key.der | gh secret set CIQ_DEVELOPER_KEY
```

The SDK and device files are cached, so CI logs in to Garmin only when the SDK version or the device list changes.

## Credits

- Weather data: [Open-Meteo](https://open-meteo.com) (CC BY 4.0), model data by MeteoSwiss.
- Fonts: Barlow Condensed (SIL OFL 1.1).
- Icons: Material Design Icons (Apache 2.0) via Nerd Fonts.
