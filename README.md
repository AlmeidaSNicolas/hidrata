<div align="center">

<img src="docs/assets/banner.svg" alt="Hidrata: drink water, hit your daily goal and unlock rewards. A drop mascot next to a progress ring." />

<br />
<br />

<img src="https://img.shields.io/badge/Swift%205.9-0B1622?style=flat-square&logo=swift&logoColor=4DB2FF" alt="Swift 5.9" />
<img src="https://img.shields.io/badge/SwiftUI-0B1622?style=flat-square&logo=swift&logoColor=4DB2FF" alt="SwiftUI" />
<img src="https://img.shields.io/badge/iOS%2016%2B-0B1622?style=flat-square&logo=apple&logoColor=4DB2FF" alt="iOS 16+" />
<img src="https://img.shields.io/badge/tests-54%20passing-0B1622?style=flat-square&logoColor=4DB2FF" alt="54 tests passing" />
<img src="https://img.shields.io/badge/license-MIT-0B1622?style=flat-square&logoColor=4DB2FF" alt="MIT license" />

**[What it is](#what-it-is)** · **[Screens](#screens)** · **[How points work](#how-points-work)** · **[How to run](#how-to-run)** · **[Decisions](DECISOES.md)**

</div>

## What it is

An iPhone app that turns drinking water into a game. You tell it your name, your height and the size of your bottle. It estimates how much water you should drink per day and gives you one big button to tap every time you finish a bottle. Hit the goal, keep a streak, earn points and spend them in a shop on skins for **Gotinha**, the drop mascot, and on colour themes.

| Part | What it does | State |
|---|---|---|
| Setup | Name, height, bottle size and your wake-up and bedtime (accepts `1,89` and `1.89`) | Run on the iOS simulator |
| Daily goal | Estimates litres per day from height, rounded to 50 ml | Done and checked |
| Today | Progress ring, bottle button, undo, streak and points | Run on the iOS simulator |
| Rewards | Points per bottle, goal bonus and streak milestones | Done and checked |
| Shop | Buy and equip Gotinha skins and colour themes | Run on the iOS simulator |
| Habits | Unlock study, running, gym and more with 15 or 30 days of hitting the water goal, buy them with points, tick them off once a day | Run on the iOS simulator |
| History | Totals, a 7-day chart against the goal and a 30-day map | Run on the iOS simulator |
| Achievements | 14 achievements (streaks, litres, habits, shop) with progress; they give no points | Run on the iOS simulator |
| Widgets | Home Screen (small, medium) and Lock Screen (circular, rectangular) widgets with today's ring, litres and streak, and a "+ bottle" button on the Home Screen ones (iOS 17+); they read a daily summary the app keeps in a shared Keychain group and queue taps for the app to record | Drawn and tested; to try on a real iPhone |
| Reminders | Spreads the bottles between your wake-up and bedtime, today and the next days. A "Reminders of today" card on the Today tab lists the times still to come. The alert plays a short water-drop sound (synthesised by [`Tools/make_drop_sound.py`](Tools/make_drop_sound.py), no third-party audio) and also shows as a banner while the app is open | Logic checked, card seen on the simulator; sound and alerts not heard on a real phone yet |

> [!NOTE]
> The screens below are real captures from the iOS simulator (iPhone 18 Pro, iOS 27.3), taken by UI tests that tap through the app. Notifications are only scheduled in the simulator; they have not been seen arriving on a real phone yet, and the drop sound has not been heard through a notification.

## Screens

<table>
<tr>
<td align="center"><img src="docs/screens-simulador/04b-config-horarios.png" width="200" alt="Setup screen with name, height, bottle chips, wake-up and bedtime and a daily goal of 2.75 litres." /><br /><sub>Setup</sub></td>
<td align="center"><img src="docs/screens-simulador/08-hoje-meta-batida.png" width="200" alt="Today screen after hitting the daily goal." /><br /><sub>Today, goal hit</sub></td>
<td align="center"><img src="docs/screens-simulador/43-dois-marcados.png" width="200" alt="Habits tab with two habits ticked for today and locked habits with progress bars." /><br /><sub>Habits</sub></td>
<td align="center"><img src="docs/screens-simulador/22-loja-crown.png" width="200" alt="Shop with Gotinha wearing a crown." /><br /><sub>Shop</sub></td>
</tr>
<tr>
<td align="center"><img src="docs/screens-simulador/31-hoje-tema-ocean.png" width="200" alt="Today screen with the Ocean dark theme." /><br /><sub>Ocean theme</sub></td>
<td align="center"><img src="docs/screens-simulador/31-hoje-tema-sunset.png" width="200" alt="Today screen with the Sunset theme." /><br /><sub>Sunset theme</sub></td>
<td align="center"><img src="docs/screens-simulador/31-hoje-tema-mint.png" width="200" alt="Today screen with the Mint theme." /><br /><sub>Mint theme</sub></td>
<td align="center"><img src="docs/screens-simulador/41-habitos-comprados.png" width="200" alt="Habits tab right after buying Study, Running and Gym." /><br /><sub>Habits bought</sub></td>
</tr>
<tr>
<td align="center"><img src="docs/screens-simulador/90-lembretes-proximos.png" width="200" alt="Today tab with the Reminders of today card listing the times still to come, the next one highlighted." /><br /><sub>Reminders of today</sub></td>
<td align="center"><img src="docs/screens-simulador/91-lembretes-depois-de-dormir.png" width="200" alt="Reminders card after bedtime saying they come back tomorrow at 08:00." /><br /><sub>After bedtime</sub></td>
<td align="center"><img src="docs/screens-simulador/92-lembretes-meta-batida.png" width="200" alt="Reminders card after the goal is hit: no more reminders today." /><br /><sub>Goal hit</sub></td>
</tr>
</table>

## How points work

| What you do | Points |
|---|---|
| Log a bottle | +10 |
| Hit the daily goal | +30 |
| 3 days in a row | +50 |
| 7 days in a row | +150 |
| 15 days in a row | +400 |
| 30 days in a row | +1000 |

- Undoing a bottle gives its points back. If that drops you below the goal, the goal bonus, the milestone bonus and that day's streak go too. Reaching the goal again gives them back once.
- The goal bonus is never paid twice for the same day, and the balance never goes below zero.
- A streak breaks when a whole day passes without hitting the goal. Today without a goal yet does not break it.

| Shop item | Kind | Price |
|---|---|---|
| Gotinha with glasses | Skin | 150 |
| Gotinha with cap | Skin | 300 |
| Gotinha with crown | Skin | 1500 |
| Deep ocean | Theme | 400 |
| Sunset | Theme | 600 |
| Mint | Theme | 800 |

Gotinha and the Water blue theme are free. You equip one skin and one theme at a time.

## What's here

| Folder | What it is | State |
|---|---|---|
| [`Sources/HidrataCore/`](Sources/HidrataCore) | Pure Swift logic with no UI: profile validation, goal, daily progress, rewards, shop, reminders, habits and storage | Checked |
| [`Sources/HidrataChecks/`](Sources/HidrataChecks) | A command line program with 225 checks, so the logic can be verified without Xcode | Passing |
| [`Tests/HidrataCoreTests/`](Tests/HidrataCoreTests) | The same cases written for Swift Testing | 54 tests passing |
| [`App/`](App) | SwiftUI screens, theme, mascot drawn in code, notifications and the drop sound | Builds and runs on the simulator |
| [`project.yml`](project.yml), [`Config/`](Config) | XcodeGen spec and entitlements for the app and the widget; `Hidrata.xcodeproj` is generated from them | Builds |
| [`Widget/`](Widget), [`Shared/`](Shared) | Widget extension and the Keychain storage shared with the app | Builds |
| [`Tools/`](Tools) | Script that generates the reminder sound | Run once; the `.caf` is in `App/Sounds/` |
| [`UITests/`](UITests) | UI tests that tap through setup, today, habits, shop and themes and save screenshots | Passing |
| [`docs/`](docs) | Banner and the simulator captures used in this README | Real captures |

The logic and the screens are separate on purpose. `HidrataCore` imports only Foundation, takes the calendar and the clock as parameters, and keeps the goal formula and the storage behind protocols, so the rules can be tested without a phone and swapped later.

The product and technical decisions are in **[DECISOES.md](DECISOES.md)**, in Portuguese. Each product decision has an alternative, a reason and a status.

## How to run

Requires macOS with Swift 5.9 or later.

```bash
git clone https://github.com/AlmeidaSNicolas/hidrata.git
cd hidrata
swift build
swift run HidrataChecks
```

The last command prints `225/225 verificacoes OK`. It works with only the Command Line Tools.

With Xcode installed, run the Swift Testing suite (54 tests):

```bash
swift test
```

### Run the app on an iPhone

Xcode is free on the Mac App Store, and a free Apple ID is enough to install on your own phone. An app installed this way expires after 7 days and you run it again from Xcode.

The Xcode project is in the repo (`Hidrata.xcodeproj`), generated from [`project.yml`](project.yml) with [XcodeGen](https://github.com/yonaskolb/XcodeGen) (free: `brew install xcodegen`). It has the app, the widget extension and the tests.

1. Open `Hidrata.xcodeproj`. If you change `project.yml` or add files (for example a sound), run `xcodegen generate` first.
2. Pick your iPhone or a simulator and press Run.
3. For a real phone, add your Apple ID in Xcode's Accounts settings and choose your Team under **Signing & Capabilities** (for the app and the widget). The widget and the app share data through a Keychain group, so the free account is enough; no App Group is needed.
4. To test a reminder without waiting, run a Debug build with the launch argument `-HidrataTestReminderIn 20` (an extra reminder 20 seconds later).

## How it was built

Most of the code was written with Claude Code (AI assistance)

## License

[MIT](LICENSE).
