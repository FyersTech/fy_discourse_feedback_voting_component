# FYERS Feedback Voting

A standalone theme component for Discourse 2026.7.0. It renders its own vote CTA beside the category in the `topic-title` outlet. It does not locate, hide, click, or proxy the plugin's existing vote button in the DOM.

## How it works
- Only renders for topics with `is_post_voting: true` in the configured category.
- Loads the first post ID and current vote metadata from `/t/{topic_id}.json`.
- Uses the Post Voting plugin's documented vote endpoint:
  - POST `/post_voting/vote` with `{ post_id, direction: "up" }`
  - DELETE `/post_voting/vote` with `{ post_id }`
- Updates the UI optimistically and rolls back if the server rejects the request.
- Uses a transparent unvoted state and FYERS blue `#101F9B` voted state.
- Animates the arrow up on vote and down on unvote.
- Requires a signed-in user; anonymous visitors see a disabled CTA.

