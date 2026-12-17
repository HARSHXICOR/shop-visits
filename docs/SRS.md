# Shop Visits: software requirements

## 1. Purpose

A field agent visits small shops all day, often without signal. The app lets them log each visit, see today's visits, and trust that nothing is lost when the network drops.

**User:** one field agent on their own iPhone.

**In scope:** Google sign-in, logging visits, today's list, an offline queue on the phone, sync with retry to Supabase, and a demo mode with a fake server.

**Out of scope:** editing or deleting visits, renaming or merging shops, sharing shops between agents, a product list, editing payments, and a manager's view.

## 2. Functional requirements

"Brief" means the take-home asked for it. "Added" means it was our decision, beyond the brief.

| ID | The app must | Source | Checked by |
| --- | --- | --- | --- |
| F1 | Let the agent log a shop name, an outcome and a note | Brief | UI test, `ViewModelTests` |
| F2 | Require a shop name and an outcome; the note is optional | Added | `ViewModelTests` |
| F3 | List today's visits, newest first | Brief | `ViewModelTests` (order not tested) |
| F4 | Keep visits on the phone after a restart | Brief | UI test, `SyncTests` |
| F5 | Show whether each visit has synced | Brief | UI test |
| F6 | Send visits to a fake endpoint | Brief | `SyncTests` |
| F7 | Retry failed visits automatically, waiting 2, 4, 8, 16, 32, then 60 seconds | Brief (timing added) | `SyncTests` |
| F8 | Also sync on opening, on saving, when the network returns, and on "Sync now" | Added | Opening: UI test. Saving and network return: by hand on a live project. Sync now: not tested |
| F9 | Keep older unsynced visits visible after midnight | Added | `ViewModelTests` |
| F10 | Ask before discarding a form with something typed in it | Added | Not tested |
| F11 | Let a reviewer simulate online, no signal and patchy signal | Added | Online and no signal: UI test. Patchy: `SyncTests` |
| F12 | Sign in with Google through Supabase | Added | By hand on a live project |
| F13 | Open offline with the saved session after the first sign-in | Added | Not tested on a live project |
| F14 | Store visits in Supabase Postgres | Added | Request: `SupabaseTests`. Database: `supabase/test.sh`. Whole path: by hand on a live project |
| F15 | Run as a demo when Supabase isn't configured | Added | UI test, `SupabaseTests` |
| F16 | Warn before signing out with unsynced visits, and keep them | Added | Keeping them: `AccountTests`. Warning: not tested |
| F17 | Offer open follow-ups and shops already visited in the form, and link visits to the same shop | Added | `ShopTests` |
| F18 | Keep branches with the same name apart by area | Added | `ShopTests` |
| F19 | Give each follow-up a date and list it, most overdue first, until the shop is visited again | Added | `ShopTests`, UI test |
| F20 | Show every visit to a shop | Added | `ShopTests`, UI test |
| F21 | Download the user's visits, so a new phone knows their shops and follow-ups | Added | `ShopTests`, `SupabaseTests` |
| F22 | Record an order's items, quantities and prices | Added | `FieldWorkTests`, UI test |
| F23 | Record a payment on any visit and show what the shop owes | Added | `FieldWorkTests`, UI test |
| F24 | Note stock and competitors | Added | Database: `supabase/test.sh`. Form: not tested |
| F25 | Keep a shop's contact, with buttons to call and open WhatsApp | Added | Numbers and links: `FieldWorkTests`. Opening them: not tested |
| F26 | Attach up to 6 photos, shrink them, and upload them after the visit | Added | `FieldWorkTests`, `SupabaseTests`. Opening and closing the camera: UI test. Taking a photo: checked by hand on an iPhone 11 |
| F27 | Notify at 9 am on the day follow-ups are due | Added | Which reminders: `FieldWorkTests`. Delivery: checked by hand on an iPhone 11 |
| F28 | Show the month's visits and sales against a target | Added | `FieldWorkTests`, `SupabaseTests` |
| F29 | Let each user switch optional features off and on, at first sign-in and in Settings, without deleting anything | Added | `FieldWorkTests`, UI test |
| F30 | Delete the account and all its data from Settings, after a confirmation | Added | `AccountTests`, `supabase/test.sh`, UI test in demo mode |
| F31 | Show the app version in Settings | Added | UI test screenshot |
| F32 | Finish sending when the user leaves the app, and ask iOS to wake it later for the rest | Added | `RecoveryTests` (the sending, not the wake-up) |
| F33 | Ask the agent to fix or delete a visit the server refuses, instead of retrying it | Added | `RecoveryTests`, `SupabaseTests` |
| F34 | Keep a half-typed visit until it is saved or discarded | Added | `RecoveryTests`, UI test |
| F35 | Record what a shop owed before, or correct its balance, on a visit | Added | `RecoveryTests`, `supabase/test.sh` |
| F36 | Download photos when a shop is opened, and remove uploaded ones from the phone after 30 days | Added | `RecoveryTests`, with a fake server |

Outcomes: Order placed, No order, Follow up, Shop closed.

## 3. Reliability rules

| ID | Rule | Checked by |
| --- | --- | --- |
| R1 | The form closes only after the visit is saved on the phone | Code only; a failed save is not tested |
| R2 | A visit is "synced" only after the server confirms it | `SyncTests` |
| R3 | Sending a visit twice creates one record, because its id never changes | `SyncTests` |
| R4 | One failing visit does not block the others | `SyncTests` |
| R5 | A visit saved during a sync is sent too | `SyncTests` |
| R6 | A visit is only shown to, and sent as, the user who logged it | `AccountTests` |
| R7 | The app never deletes its database to recover from an error | Code only |

## 4. Security

| ID | Rule | Checked by |
| --- | --- | --- |
| S1 | A user can read and add only their own shops and visits | `supabase/test.sh` |
| S2 | Nobody can change a shop or visit, or delete a visit, through the app's key | `supabase/test.sh` |
| S3 | Signed-out users can do nothing | `supabase/test.sh` |
| S4 | The session is kept in the Keychain | Supabase SDK's default |
| S5 | No keys or secrets in the repository | `.gitignore`, review |
| S6 | A user can add and see photos only in their own folder, and only read their own target | `supabase/test.sh` |

## 5. Other requirements

- iPhone, iOS 18 or later. Tested on iOS 27.0 only.
- One direct dependency: `supabase-swift`, pinned to 2.55.8.
- Follows [the design system](DESIGN_SYSTEM.md): system text styles, 4.5:1 text contrast, 44 point targets, dark mode. The main flow is checked at a very large text size. VoiceOver has not been tested.
- In demo mode, visits never leave the phone.

## 6. Data

| Field | Type | Notes |
| --- | --- | --- |
| ownerID | Text | The user who logged it; `user_id` on the server |
| id | UUID | Created on the phone; sent with every attempt |
| shopID | UUID | Worked out from the shop's name and area |
| shopName | Text | Required |
| shopArea | Text | May be empty |
| followUpOn | Date, no time | Only for follow-ups |
| outcome | Text | One of the four outcomes |
| note | Text | May be empty |
| items | List | Name, quantity and price of each; only for orders |
| collectedPaise | Number | Money is in paise, as whole numbers |
| adjustmentPaise | Number | An earlier debt or a balance correction; can be negative |
| stockNote, competitorNote | Text | May be empty |
| contactName, contactPhone | Text or empty | Only when the visit changed the shop's contact |
| photos | Photos | JPEG; stored on the server as `<user>/<visit>/<kind>-<photo>.jpg` in the private `visit-photos` bucket |
| createdAt | Date | Decides which day the visit belongs to |
| syncedAt | Date or empty | Empty until the server confirms |
| failedAttempts | Number | Only on the phone |
| isRefused | Yes or no | Only on the phone |

On the server, `visits` holds these fields except photos and the last three, plus `received_at`, which the server sets. `shops` holds one row per shop, and every visit must point at one. Both use `(user_id, id)` as the primary key, so anything sent twice is ignored. `targets` holds one row per user per month, and the app can only read it.

## 7. Known gaps

- iOS decides when to wake the app to sync, and never does after a force-quit. Not yet seen on a real phone.
- Anyone can correct the balance of their own shops, with no approval.
- An App Store release would need a login that meets guideline 4.8, such as Sign in with Apple.
