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

## Install
1. Disable and remove previous FYERS Feedback Vote CTA components from the active theme.
2. Upload this ZIP as a new theme component.
3. Attach it to the Material Design Theme.
4. Keep `feedback_category_name` set to `Feedback & Feature Requests`.
5. Keep the Discourse Post Voting plugin enabled and configure the category to use Post Voting.
6. Test with a regular member account: vote, refresh, unvote, refresh.

## Important
This is a new frontend voting control, not a replacement backend. It uses the existing Post Voting plugin API and therefore still requires that plugin. The component has been checked for ZIP integrity, but it has not been compiled or tested on your staging instance. Test on staging before production.
