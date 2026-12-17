# Shop Visits

An iPhone app for field agents who visit shops. Log a visit, take the order, record a payment, and lose nothing when the signal drops.

Everything is saved on the phone first and sent to the server when there is signal.

**Contents:** [Features](#features) · [Run it](#run-it) · [Try it offline](#try-it-offline) · [Architecture](#architecture) · [How sync works](#how-sync-works) · [Data model](#data-model) · [Backend](#backend) · [Security and privacy](#security-and-privacy) · [Project structure](#project-structure) · [Tests](#tests) · [Limits and next steps](#limits-and-next-steps)

## Features

| Feature | What it does | Can be switched off |
| --- | --- | --- |
| Visits | Shop, area, outcome and note. Works without signal | No |
| Shops | Recognises shops visited before, and shows each one's history | No |
| Follow-ups | Stay at the top of Today until the shop is visited again | No |
| Order items | Item, quantity and price, with a total | Yes |
| Payments | Money collected, what the shop still owes, and what it owed before | Yes |
| Photos | Shelf, shopfront or bill, up to 6 per visit | Yes |
| Shop contacts | Owner's name and number, with call and WhatsApp buttons | Yes |
| Follow-up reminders | One notification at 9 am on a day with follow-ups | Yes |
| Monthly progress | Visits and sales this month, against a target set on the server | Yes |
| Stock and competitor notes | Two extra notes on each visit | Yes, and off at first |

A new user chooses the optional features on first sign-in, and can change them in **Settings**. Switching one off hides it and deletes nothing. Settings also has **Delete account** and the app version.

## Built with

| Part | Choice |
| --- | --- |
| App | Swift 6, SwiftUI, iOS 18 or later, iPhone only |
| Storage on the phone | SwiftData |
| Backend | Supabase: Google sign-in, Postgres, file storage and one Edge Function |
| Only direct dependency | [supabase-swift](https://github.com/supabase/supabase-swift) 2.55.8 |

## Run it

You need a Mac with Xcode 26 or later and an iPhone simulator. Built and tested with Xcode 27.1 on iOS 27.0.

```bash
./run.sh        # build and open in the simulator
./run.sh test   # run the app's tests
```

The first build downloads the Supabase package, so it needs internet and takes longer.

### Demo or live

| Mode | When | Server |
| --- | --- | --- |
| Demo | No Supabase settings (the default) | A fake one inside the app. No account needed |
| Live | `Config/Supabase.local.xcconfig` exists | Your Supabase project, with Google sign-in |

To go live, follow [docs/SUPABASE_SETUP.md](docs/SUPABASE_SETUP.md). Git ignores the settings file. To run on a real iPhone, also choose your team in Xcode under Signing & Capabilities.

## Try it offline

Tap **Try the demo**, choose your features and tap **Start**. The account menu (top right) then controls the fake network:

| Setting | What the fake server does |
| --- | --- |
| Online | Accepts everything |
| No signal | Fails every request |
| Patchy signal | Stores what was sent, but loses every other reply |

1. Choose **No signal** and log a visit. It is listed as "Not synced, will retry".
2. Quit the app and open it again. The visit is still there.
3. Choose **Online**. The visit syncs.

## Architecture

The app uses MVVM, grouped by feature. Views show state and pass on taps. View models hold the screen logic. The store is the only code that writes visits to the phone's database, and the sync engine is the only code that exchanges visits with the server.

```mermaid
flowchart TD
    subgraph Phone
        V["Views (SwiftUI)"] --> VM["View models"]
        VM --> ST["VisitStore"]
        VM --> DR["DraftStore"]
        VM --> SE["SyncEngine"]
        VM --> RE["Reminders"]
        VM --> AU["AuthService"]
        SE --> ST
        BG["iOS background wake-up"] --> SE
        ST --> DB[("SwiftData")]
        DR --> FI[("Draft files")]
        SE --> API["VisitAPI"]
    end
    API -->|live| PG[("Postgres: shops, visits, targets")]
    API -->|live| PH[("Storage: photos")]
    API -->|demo and tests| FK["Fake server"]
    AU -->|live| GA["Supabase Auth with Google"]
    AU -->|delete account| FN["delete-account function"]
```

| Piece | Its job |
| --- | --- |
| `AppServices` | Builds everything once and connects it. Picks demo or live |
| `SessionViewModel` | Decides between sign-in and the app, and handles sign-out and account deletion |
| `TodayViewModel` | Works out today's list, shops, follow-ups and month progress from the visits |
| `LogVisitViewModel` | Form rules, suggestions and saving |
| `VisitStore` | Reads and writes one user's visits. Every write is saved at once |
| `DraftStore` | Keeps half-typed visits |
| `SyncEngine` | Sends, downloads and retries |
| `BackgroundSync` | Asks iOS to wake the app later to send what is left |
| `VisitAPI` | What the app needs from a server. `SupabaseVisitAPI` is real and `StubVisitAPI` is fake |
| `AuthService` | Sign-in, with a Google version and a demo version |

`VisitAPI` and `AuthService` are protocols, so the same screens and sync code run in the demo, in tests and live.

### Main decisions

1. **Once the server has a visit, it never changes.** Mistakes are put right by a later visit. Only a visit the server refused can be fixed or deleted. Two phones can't disagree about a visit, so there is nothing to merge.
2. **Everything else is worked out from the visits.** Shops, contacts, balances, follow-ups and progress have no saved state of their own on the phone that could fall out of step.
3. **Ids are made on the phone.** Sending the same visit twice gives one row.
4. **A shop's id comes from its name and area,** ignoring capitals and spacing. Two phones that add the same shop offline get the same id. The area tells branches apart.
5. **Money is whole paise,** never decimals, so totals are exact.

## How sync works

```mermaid
sequenceDiagram
    actor Agent
    participant App
    participant Phone as Phone database
    participant Server
    Agent->>App: Save visit
    App->>Phone: Save visit and photos together
    Phone-->>App: Saved
    App-->>Agent: Form closes
    App->>Server: Send shop, then visit
    alt Reply arrives
        Server-->>App: Stored
        App->>Phone: Mark visit synced
        App->>Server: Send its photos
    else No signal or lost reply
        App->>App: Wait, then send the same ids again
    else Server refuses the visit
        Server-->>App: Refused
        App-->>Agent: Ask to fix or delete it
    end
```

- **Saved first, sent second.** The form closes only once the visit is in the phone's database. If saving fails, it stays open with what was typed.
- **Synced means confirmed.** If the app is killed mid-send, the visit is still unsynced and is sent again.
- **Resending is safe.** The server ignores a visit or shop it already has, and a photo that is already there counts as sent.
- **One failure doesn't block the rest.** Each visit is tried once per pass.
- **Photos go last,** so a large one never holds up a visit. A visit shows "Synced" only when its photos are up too.
- **Retries** wait 2, 4, 8, 16 and 32 seconds, then 60 seconds each time.
- **Sync starts** when the app opens, a visit is saved, the network returns, or the user taps **Sync now**.
- **In the background,** the app finishes what it is sending when the user leaves, then asks iOS to wake it later for the rest. iOS decides when, and never does if the user force-quits the app or turns off Background App Refresh.
- **A refused visit isn't retried forever.** If the server won't accept what a visit says, the agent is asked to fix or delete it. It is also tried once each time the app opens, in case the server was the problem.
- **Downloads** ask only for visits that reached the server since the last one, with a five-minute overlap. This is how a new phone gets its history.

| Status | Meaning |
| --- | --- |
| Waiting to sync | Saved, not tried yet |
| Syncing… | Being sent now |
| Not synced, will retry | At least one attempt failed |
| Refused by the server, needs fixing | The visit itself is the problem. Open it to fix or delete it |
| Photos waiting to upload | The server has the visit, but not all its photos |
| Synced | The server has everything |

Unsynced visits from earlier days stay on Today under "Earlier, not synced yet".

**Half-typed visits** are kept too. A second after typing pauses, or as soon as the user leaves the app, the form is saved on the phone. It comes back the next time the form is opened, until it is saved or discarded.

## Data model

On the phone, SwiftData stores two things:

- **`Visit`**: who, which shop, outcome, note, order items, payment, extra notes, contact, balance correction, follow-up date and sync state.
- **`VisitPhoto`**: a compressed JPEG linked to its visit.

These are worked out from the visits:

| Value | Rule |
| --- | --- |
| Shop contact | The latest one recorded on a visit |
| Balance | All orders minus all payments, plus any corrections. Negative means paid in advance |
| Follow-up due | Set if the latest visit to the shop asks for one. Any newer visit clears it |
| Month progress | Visits, sales and collections since the 1st |

**Correcting a balance.** The form shows what is on record under "Owed before". Typing a different amount records the difference on that visit, so a debt from before the app, or a wrong amount, can be put right without changing an old visit. The shop's page shows every correction.

**Photos** stay on the phone for 30 days after upload, then are removed to save space. They are downloaded again, on any phone, when the shop's page is opened.

Feature choices and the last known target are kept per user in `UserDefaults`. Drafts are files, also kept per user.

On the server:

```mermaid
erDiagram
    USERS ||--o{ SHOPS : adds
    USERS ||--o{ VISITS : logs
    USERS ||--o{ TARGETS : "is set"
    SHOPS ||--o{ VISITS : receives
    SHOPS {
        uuid user_id PK
        uuid id PK
        text name
        text area
    }
    VISITS {
        uuid user_id PK
        uuid id PK
        uuid shop_id FK
        text outcome
        text note
        jsonb items
        bigint collected_paise
        bigint adjustment_paise
        date follow_up_on
        timestamptz created_at
        timestamptz received_at
    }
    TARGETS {
        uuid user_id PK
        date month PK
        int visits
        bigint sales_paise
    }
```

`visits` also holds a copy of the shop's name and area, the stock and competitor notes, and the contact.

## Backend

Everything is in `supabase/`.

| Part | What the app may do |
| --- | --- |
| `shops` and `visits` tables | Read and add its own user's rows. Never change or delete |
| `targets` table | Read its own user's rows. The company sets them in the dashboard |
| `visit-photos` bucket | Add and read its own user's photos. Private, JPEG only, 5 MB each |
| `delete-account` function | Delete the signed-in user's own account |

Photos are stored at `<user id>/<visit id>/<kind>-<photo id>.jpg`.

**Migrations.** Run the files in `supabase/migrations` once each, oldest first:

1. `20261217000000_create_visits.sql`
2. `20261217120000_add_shops_and_follow_ups.sql`
3. `20261217180000_add_orders_photos_and_targets.sql`
4. `20261217210000_add_balance_corrections.sql`

Without the fourth, only visits that correct a balance fail to sync. They wait and go through once it has been run.

### Deleting an account

1. The app pauses sync, so nothing is uploaded during the deletion.
2. `delete-account` finds the user from their sign-in token, never from anything else in the request.
3. It deletes their photos, then the user. The database removes their visits, shops and targets with them.
4. Only after the server confirms does the app clear that user's data from the phone. If anything fails, the phone keeps everything and the user can try again.

This can't be undone, and it includes every payment the user recorded.

The function checks the token itself, so Supabase's "Verify JWT with legacy secret" must be **off** for it. `supabase/config.toml` records this.

## Security and privacy

- **Row level security** on every table limits each user to their own rows.
- **Visits can't be rewritten.** The app has no permission to update or delete one, and the server sets `received_at`.
- **Only the publishable key is in the app.** The service role key is used only by `delete-account`, on the server.
- **Visits stay with whoever logged them.** Signing out keeps unsent visits on the phone, and they are only ever sent as that user.
- **Photos lose their location** and other hidden details when they are compressed to at most 1600 pixels.
- **Permissions are asked for when needed:** the camera when taking a photo, and notifications when the first follow-up is saved or reminders are switched on.
- **Signal is needed to sign in and to delete an account.** After sign-in, the saved session opens the app offline.

## Project structure

```
ShopVisits/
  App/                 entry point; builds and connects everything
  Core/
    Networking/        VisitAPI, its Supabase and fake versions, and settings
    Storage/           VisitStore, drafts and the saved monthly target
    Services/          SyncEngine, background sync, reminders, photo compression
  DesignSystem/        spacing, sizes, buttons, badges, layouts
  Features/
    Auth/              sign-in, session and the first screen to show
    Settings/          first-run choices, Settings and feature switches
    Visits/            Models, ViewModels and Views for visits and shops
  Resources/           Info.plist, colours and icon
ShopVisitsTests/       unit tests
ShopVisitsUITests/     tests that drive the real app
supabase/
  migrations/          database tables and rules
  functions/           delete-account
  tests/               database and function tests
Config/                Supabase settings (empty means demo)
docs/                  requirements, design system and Supabase setup
```

To follow the main idea, read `SyncEngine.swift`, then `VisitStore.swift`, then `Shop.swift`.

**Adding a file:** add it in Xcode, or run `xcodegen` to regenerate the project from `project.yml`.

**More detail:** [requirements](docs/SRS.md) · [design system](docs/DESIGN_SYSTEM.md) · [Supabase setup](docs/SUPABASE_SETUP.md)

## Tests

```bash
./run.sh test        # 54 unit tests and 6 UI tests
./supabase/test.sh   # database rules and the delete-account function
```

The second needs `brew install postgresql@16`, with its `bin` folder on your `PATH`, and Node 22.18 or later. It uses a temporary local database and never touches a Supabase project. UI tests always run in demo mode.

| File | Covers |
| --- | --- |
| `SyncTests` | Saving, reopening, retries, lost replies, and visits saved during a sync |
| `ShopTests` | Recognising shops and branches, follow-ups, and downloading to a new phone |
| `FieldWorkTests` | Amounts, balances, contacts, photos, targets and reminders |
| `RecoveryTests` | Drafts, refused visits, balance corrections, photos coming back, and background sync |
| `ViewModelTests` | Form rules, and what stays on Today after midnight |
| `AccountTests` | Keeping users' visits apart, signing out and deleting an account |
| `SupabaseTests` | The exact requests sent to Supabase, checked against a fake server |
| `DesignSystemTests` | Text contrast in light, dark and high contrast |
| `RestartUITests` | Offline visit and restart, half-typed visit and restart, follow-ups, balances, the camera, and feature switches |
| `supabase/tests/rls.sql` | Migrations and row level security |
| `supabase/tests/delete_account.test.ts` | Who can delete an account, and what happens when it fails |

### Checked by hand on a live Supabase project

- Signed in with Google, logged a visit, and saw it arrive in Postgres.
- Logged a visit with Wi-Fi off. It synced by itself when Wi-Fi came back.
- Called `delete-account` with missing and forged sign-ins. All were refused.
- Ran all four migrations. Existing visits were kept, and signed-out users can't read them.

### Checked on an iPhone 11 (iOS 27.2), in demo mode

- Took a photo with the camera and added it to a visit.
- A reminder arrived while the app was in the background. The time was brought forward for the test.
- The call button showed the iPhone's call prompt, and the WhatsApp button opened WhatsApp.
- Logged a visit offline, restarted the app, and it synced.

### Not checked yet

- Uploading photos, orders and payments to a live project, and downloading the photos again.
- Deleting a real account on a live project.
- iOS waking the app to sync in the background.

## Limits and next steps

**Before real use**

- **Decide how long to keep payment records.** Deleting an account deletes them too.
- **For the App Store:** add a login that meets guideline 4.8, such as Sign in with Apple, and replace the `com.example.ShopVisits` app ID.

**Later**

- A misspelt shop becomes a second shop. There is no merge or rename.
- Shops belong to one agent. A team would need a shared list.
- Anyone can correct the balance of their own shops. A company may want a manager to approve that.
- There is no product or price list. Items are typed, or picked from earlier orders.
- There is no manager's screen. Targets are set in the Supabase dashboard.
- Phone numbers without a country code are treated as Indian.
- The fake server forgets what it received when the app quits.
