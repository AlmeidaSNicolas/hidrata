<div align="center">

<img src="docs/assets/banner.svg" alt="Hidrata: drink water, hit your daily goal and unlock rewards. A drop mascot next to a progress ring." />

<br />
<br />

<img src="https://img.shields.io/badge/Swift%205.9-0B1622?style=flat-square&logo=swift&logoColor=4DB2FF" alt="Swift 5.9" />
<img src="https://img.shields.io/badge/SwiftUI-0B1622?style=flat-square&logo=swift&logoColor=4DB2FF" alt="SwiftUI" />
<img src="https://img.shields.io/badge/iOS%2016%2B-0B1622?style=flat-square&logo=apple&logoColor=4DB2FF" alt="iOS 16+" />
<img src="https://img.shields.io/badge/checks-122%20passing-0B1622?style=flat-square&logoColor=4DB2FF" alt="122 checks passing" />

**[What it is](#what-it-is)** · **[Screens](#screens)** · **[How points work](#how-points-work)** · **[How to run](#how-to-run)** · **[Decisions](DECISOES.md)**

</div>

## What it is

An iPhone app that turns drinking water into a game. You tell it your name, your height and the size of your bottle. It estimates how much water you should drink per day and gives you one big button to tap every time you finish a bottle. Hit the goal, keep a streak, earn points and spend them in a shop on skins for **Gotinha**, the drop mascot, and on colour themes.

| Part | What it does | State |
|---|---|---|
| Setup | Name, height and bottle size (accepts `1,89` and `1.89`) | Written, not run on a device yet |
| Daily goal | Estimates litres per day from height, rounded to 50 ml | Done and checked |
| Today | Progress ring, bottle button, undo, streak and points | Written, not run on a device yet |
| Rewards | Points per bottle, goal bonus and streak milestones | Done and checked |
| Shop | Buy and equip Gotinha skins and colour themes | Written, not run on a device yet |
| Reminders | Spreads the remaining bottles between wake-up and bedtime | Logic done and checked, notifications not run yet |

> [!IMPORTANT]
> The logic is checked, but the screens have **never been compiled for iOS or run on a simulator**. The images below are design previews drawn from the same layout and colours as the SwiftUI code, not screenshots of the running app.

## Screens

<table>
<tr>
<td align="center"><img src="docs/assets/screen-setup.svg" width="240" alt="Setup screen with name, height and bottle size, and a daily goal of 2.75 litres." /><br /><sub>Setup</sub></td>
<td align="center"><img src="docs/assets/screen-today.svg" width="240" alt="Today screen with a progress ring at 1.5 of 2.75 litres, the Gotinha mascot and a big button to log a bottle." /><br /><sub>Today</sub></td>
<td align="center"><img src="docs/assets/screen-today-dark.svg" width="240" alt="The same today screen in dark mode." /><br /><sub>Today, dark mode</sub></td>
<td align="center"><img src="docs/assets/screen-shop.svg" width="240" alt="Shop with a 520 point balance, Gotinha wearing glasses, and six items to buy or equip." /><br /><sub>Shop</sub></td>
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
| [`Sources/HidrataCore/`](Sources/HidrataCore) | Pure Swift logic with no UI: profile validation, goal, daily progress, rewards, shop, reminders and storage | Checked |
| [`Sources/HidrataChecks/`](Sources/HidrataChecks) | A command line program with 122 checks, so the logic can be verified without Xcode | Passing |
| [`Tests/HidrataCoreTests/`](Tests/HidrataCoreTests) | The same cases written for Swift Testing | Not run yet, needs Xcode |
| [`App/`](App) | SwiftUI screens, theme, mascot drawn in code and notifications | Not compiled for iOS yet |
| [`docs/assets/`](docs/assets) | The images in this README | Design previews |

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

The last command prints `122/122 verificacoes OK`. It works with only the Command Line Tools.

With Xcode installed, run the Swift Testing suite:

```bash
swift test
```

### Run the app on an iPhone

Xcode is free on the Mac App Store, and a free Apple ID is enough to install on your own phone. An app installed this way expires after 7 days and you run it again from Xcode.

1. In Xcode: **File > New > Project > iOS > App**. Name it `Hidrata`, interface SwiftUI, language Swift. Save it outside this folder.
2. Delete the generated `ContentView.swift` and `...App.swift`.
3. **File > Add Package Dependencies > Add Local...**, pick this folder and add the `HidrataCore` product to the app target.
4. Drag the files from `App/` into the project.
5. Pick your iPhone or a simulator and press Run. For a real phone, add your Apple ID in Xcode's Accounts settings and choose your Team under **Signing & Capabilities**.

## How it was built

Most of the code was written with Claude Code (AI assistance), and I review the decisions. I chose the product, the mascot and the rules above, and the open decisions are tracked in [DECISOES.md](DECISOES.md). That is why the checks and the "not run yet" labels above are there: they say what has been proven and what has not.
