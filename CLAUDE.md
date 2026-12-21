# آلي ضد آلي (Aly vs Aly)

An iPad game for two players on one device: each builds and programs a robot, then the robots fight by themselves.

## Commands
- Check everything (run before saying done): `mise run check`, then `mise run build`
- Tests: `mise run test`  ·  Single test: `swift test --package-path BattleCore --filter <name>`
- Lint: `mise run lint`  ·  Format: `mise run format`
- Open in Xcode: `mise run project && open AlyVsAly.xcodeproj`

## Layout
- `BattleCore/`: all the rules, with no UI. Same blueprints and seed always give the same battle.
- `App/`: SwiftUI and SpriteKit. It draws `Battle` and never changes the rules.
- `project.yml`: the source of the Xcode project. The `.xcodeproj` is generated and not committed.

## Gotchas
- `mise run check` does not compile `App/`. Run `mise run build` after changing it.
- Use only the battle's own generator for randomness in `BattleCore`, or battles stop being repeatable.
- After changing any number in `BattleCore`, look at the line `readyRobotsAreBalanced` prints.
