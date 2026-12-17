# Shop Visits: software requirements

## 1. Purpose

A field agent visits small shops all day, often without signal. The app lets them log each visit, see today's visits, and trust that nothing is lost when the network drops.

**User:** one field agent on their own iPhone.

**In scope:** Google sign-in, logging visits, today's list, an offline queue on the phone, sync with retry to Supabase, and a demo mode with a fake server.

**Out of scope:** editing or deleting visits, visit history, downloading visits to a new phone, a manager's view, shop photos, and sync while the app is closed.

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
| F8 | Also sync on opening, on saving, when the network returns, and on "Sync now" | Added | Opening: UI test. Others: not tested |
| F9 | Keep older unsynced visits visible after midnight | Added | `ViewModelTests` |
| F10 | Ask before discarding a form with something typed in it | Added | Not tested |
| F11 | Let a reviewer simulate online, no signal and patchy signal | Added | Online and no signal: UI test. Patchy: `SyncTests` |
| F12 | Sign in with Google through Supabase | Added | Sign-in prompt opens; not tested against a real project |
| F13 | Open offline with the saved session after the first sign-in | Added | Not tested against a real project |
| F14 | Store visits in Supabase Postgres | Added | Request: `SupabaseTests`. Database: `supabase/test.sh` |
| F15 | Run as a demo when Supabase isn't configured | Added | UI test, `SupabaseTests` |
| F16 | Warn before signing out with unsynced visits, and keep them | Added | Keeping them: `AccountTests`. Warning: not tested |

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
| S1 | A user can read and add only their own visits | `supabase/test.sh` |
| S2 | Nobody can change or delete a visit through the app's key | `supabase/test.sh` |
| S3 | Signed-out users can do nothing | `supabase/test.sh` |
| S4 | The session is kept in the Keychain | Supabase SDK's default |
| S5 | No keys or secrets in the repository | `.gitignore`, review |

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
| shopName | Text | Required |
| outcome | Text | One of the four outcomes |
| note | Text | May be empty |
| createdAt | Date | Decides which day the visit belongs to |
| syncedAt | Date or empty | Empty until the server confirms |
| failedAttempts | Number | Only on the phone |

The server stores the first six fields plus `received_at`, which it sets itself. Its primary key is `(user_id, id)`, so a repeated visit is ignored.

## 7. Known gaps

- Sync stops while the app is in the background.
- A visit the server rejects is retried forever.
- A half-typed form is lost if the app is killed.
- An App Store release would need a login that meets guideline 4.8, such as Sign in with Apple, and account deletion.
