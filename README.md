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
- **Shops are recognised.** The form lists open follow-ups and recent shops to pick from, and narrows them as you type. A shop's id is worked out from its name and area, ignoring capitals and spacing, so two phones that add it offline agree. An area tells branches apart.
- **Follow-ups come back.** A follow-up has a date and stays at the top of Today until a newer visit to that shop. It is worked out from the visits, so there is no separate state to fall out of step.
- **Orders and payments.** An order can list items with a quantity and price, and any visit can record a payment. What a shop owes is all its orders minus all its payments, worked out from the visits.
- **Photos follow their visit.** They are shrunk to 1600 pixels without their location, saved in the same step as the visit, and uploaded after it. A visit only shows "Synced" once its photos are up too.
- **Contacts, stock and competitors.** A shop's owner and number carry over to the next visit, with buttons to call or open WhatsApp. Numbers without a country code are taken as Indian.
- **Reminders.** One notification at 9 am on a day with follow-ups, naming the shops. They are set on the phone, so they need no signal. Permission is asked when the first follow-up is saved.
- **Targets.** Today shows the month's visits and sales against a target the company sets on the server.
- **Only what you need.** Order items, payments, photos, contacts, reminders, monthly progress and extra notes can each be switched off, on first sign-in or later in Settings. That hides them and deletes nothing. Choices are kept per user on the phone.
- **Deleting an account** is in Settings. The `delete-account` function on the server removes the user's photos, then the user and everything of theirs. The phone is cleared only after the server confirms.
- **Nothing to merge.** Visits are added, never edited. Downloading them on a new phone just means adding the ones it lacks.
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
- `ShopVisitsTests/ShopTests.swift`: recognising shops, branches, follow-ups opening and clearing, and downloading to a new phone.
- `ShopVisitsTests/FieldWorkTests.swift`: amounts, balances, contacts, photos, targets and reminders.
- `ShopVisitsTests/AccountTests.swift`: one user's visits never appear or sync as another's, and signing out keeps them.
- `ShopVisitsTests/SupabaseTests.swift`: the exact request sent to Supabase, checked against a fake server.
- `ShopVisitsTests/DesignSystemTests.swift`: text contrast in light, dark and high contrast.
- `supabase/test.sh`: the row level security rules on a temporary local Postgres (needs `brew install postgresql@16`).
- `ShopVisitsUITests/RestartUITests.swift`: logs a visit with no signal, kills the app, reopens it, and checks that the visit is there and then syncs. Also logs a follow-up and clears it with a second visit, and checks that an order and a payment leave the right balance.

### Checked by hand on a live Supabase project

- Signed in with Google, logged a visit, and saw it arrive in Postgres.
- Turned Wi-Fi off and logged a visit. It was listed as "Not synced, will retry", then synced by itself when Wi-Fi came back.

## Limits, and what I'd do next

- **First change: sync in the background.** Retries run only while the app is open. I'd add `BGTaskScheduler` so visits go out with the phone in a pocket.
- Tell apart "no signal" and "the server rejected this visit". Both are retried forever today; a rejected visit should ask the agent to fix it.
- A half-typed form is lost if the app is killed before Save. I'd store drafts.
- A misspelt shop becomes a second shop. I'd add a way to merge or rename shops.
- Shops belong to one agent. A team would need a shared shop list.
- Photos upload but don't download, so a new phone shows the visits without their photos. Uploaded photos also stay on the phone.
- A balance starts at zero. There is no way to enter what a shop owed before, and a wrong amount can't be edited, only balanced by a later visit.
- Items are typed or picked from earlier orders. A company would want its own product and price list.
- Targets are set in the Supabase dashboard, as there is no manager's screen.
- Before an App Store release: offer a login that meets guideline 4.8, such as Sign in with Apple.
- The fake server lives inside the app and forgets what it received when the app quits.
- No screen recording.
