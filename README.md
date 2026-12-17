# Shop Visits

An iPhone app for a field agent: log a shop visit, see today's visits, and lose nothing when the signal drops. SwiftUI and SwiftData, with Supabase for Google sign-in and Postgres.

## Run it

You need a Mac with Xcode 26 or later and an iPhone simulator (iOS 18+). Built and tested with Xcode 27.1 on iOS 27.0.

```
./run.sh        # build and open in the simulator
./run.sh test   # run the app's tests
```

The first build downloads the Supabase package, so it needs internet and takes longer.

**No account is needed.** Without Supabase settings the app runs as a demo against a fake server. To use Google sign-in and a real database, follow [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md).

## Try it

Tap **Try the demo**. The account menu (top right) then controls the fake network:

| Setting | What the fake server does |
| --- | --- |
| Online | Accepts every visit |
| No signal | Fails every request |
| Patchy signal | Stores the visit, but loses every other reply |

1. Choose **No signal** and log a visit. It is listed as "Not synced, will retry".
2. Quit the app and open it again. The visit is still there.
3. Choose **Online**. The visit syncs.

## How it works

- **Saved first, sent second.** The form closes only once the visit is in the phone's database. If saving fails, the form stays open with what was typed.
- **Synced means confirmed.** A visit counts as synced only after the server replies. If the app dies mid-send, the visit is still unsynced and is sent again.
- **Resending is safe.** Each visit gets its id on the phone. If a reply is lost, the phone sends the same id again and the server keeps one copy. In Supabase, the primary key `(user_id, id)` guarantees it.
- **Retries** wait 2, 4, 8, 16, 32, then 60 seconds. The app also syncs on opening, on saving, when the network returns, and on **Sync now**.
- **Visits belong to whoever logged them.** Signing out keeps unsent visits on the phone, and they are only ever sent as that user. The database's row level security refuses anything else.
- **Signal is only needed to sign in.** After that the saved session opens the app offline.
- **Older unsynced visits stay visible** under "Earlier, not synced yet", so nothing is stuck out of sight after midnight.

## Structure

MVVM, grouped by feature. See also the [requirements](docs/SRS.md) and the [design system](docs/DESIGN_SYSTEM.md).

```
ShopVisits/
  App/                 entry point; builds and connects everything
  Core/
    Networking/        VisitAPI, with a Supabase version and a fake one
    Storage/           VisitStore, the only code that writes to the database
    Services/          SyncEngine, which sends and retries
  DesignSystem/        spacing, sizes, buttons, badges, layouts
  Features/
    Auth/              Google or demo sign-in; SessionViewModel picks the screen
    Visits/            today's list and the form: Models, ViewModels, Views
supabase/              database migration and its tests
Config/                Supabase settings (empty means demo)
```

Views show state and pass on taps. View models hold the screen logic and call the store and sync engine. To follow the main idea, start with `SyncEngine.swift`.

## Tests

- `ShopVisitsTests/SyncTests.swift`: saving and reopening the database, failure then recovery, automatic retry delays, lost replies, one failure not blocking other visits, and a visit saved during a sync.
- `ShopVisitsTests/ViewModelTests.swift`: form rules, a saved visit appearing in the list, and what stays visible after midnight.
- `ShopVisitsTests/AccountTests.swift`: one user's visits never appear or sync as another's, and signing out keeps them.
- `ShopVisitsTests/SupabaseTests.swift`: the exact request sent to Supabase, checked against a fake server.
- `ShopVisitsTests/DesignSystemTests.swift`: text contrast in light, dark and high contrast.
- `supabase/test.sh`: the row level security rules on a temporary local Postgres (needs `brew install postgresql@16`).
- `ShopVisitsUITests/RestartUITests.swift`: logs a visit with no signal, kills the app, reopens it, and checks that the visit is there and then syncs.

## Limits, and what I'd do next

- **First change: sync in the background.** Retries run only while the app is open. I'd add `BGTaskScheduler` so visits go out with the phone in a pocket.
- Tell apart "no signal" and "the server rejected this visit". Both are retried forever today; a rejected visit should ask the agent to fix it.
- A half-typed form is lost if the app is killed before Save. I'd store drafts.
- Visits are sent to Supabase but not downloaded, so a new phone starts with an empty list.
- Before an App Store release: offer a login that meets guideline 4.8, such as Sign in with Apple, and add account deletion.
- The fake server lives inside the app and forgets what it received when the app quits.
- No shop photo or screen recording; I kept to the core plus tests.
