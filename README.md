# FYERS Idea Vote (theme component)

A new vote button for **Feedback & Feature Requests** topics: `↑ Vote · 12` → `↑ Voted · 13` in FYERS blue.
It only changes the front end. The native **Discourse Topic Voting** plugin still stores votes, applies limits and checks permissions.
Built and checked against the Topic Voting source at Discourse tag `v2026.7.0`.

## Settings
| Setting | Default | Notes |
|---|---|---|
| `vote_categories` | empty | Category picker. Use this one. |
| `fallback_category_name` | Feedback & Feature Requests | Only used if `vote_categories` is empty. |
| `hide_native_header_vote` | true | Hides the native vote box in the header that appears on scroll, only on topics showing the FYERS button. |
| `voted_color` | #101F9B | Voted background colour. |
| `vote_placement` | category_right | `category_right`: on the category row, at the right edge of the title. `beside_category`: straight after the category name. `below_title`: own line under the category. The button renders from the `topic-title` outlet and is moved into the category row. If the row isn't found, it stays below the title. |


## Verified from plugin source (v2026.7.0)
- Endpoints `POST /voting/vote` and `/voting/unvote` with `topic_id`. The response includes `vote_count`, `can_vote`, `vote_limit` and `votes_left`.
- `vote_count`, `user_voted`, `votes_exceeded`, `vote_limit` and `votes_left` are registered with `addModelField`, so the UI updates when they change.
- `vote_limit` is `null` when vote limits are off, so the `=== 0` "locked" check doesn't block anyone.
- The server does **not** reject votes on closed topics. Only the client blocks them (in the native plugin and here too). If closed topics must be blocked strictly, that needs a server change.

