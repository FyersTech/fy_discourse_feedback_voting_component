import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { next } from "@ember/runloop";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { deferAnonymousAction } from "discourse/lib/anonymous-action";
import { i18n } from "discourse-i18n";
import { modifier } from "ember-modifier";
import { settings } from "virtual:theme";

// Front end only. The native Topic Voting plugin stores votes, applies
// limits and checks permissions. This component calls its endpoints.
//
// Renders from the "topic-title" outlet (reliable on every theme), then moves
// the button into the category row with in-element when placement asks for
// it. If the row is not found, the button stays below the title.

const CATEGORY_ROW_SELECTORS = [
  ".topic-category",
  ".title-wrapper .topic-category",
  ".title-wrapper .badge-category__wrapper",
];

const VoteButton = <template>
  <div class="fyers-idea-vote" style={{@c.colorStyle}}>
    <button
      type="button"
      class={{@c.buttonClass}}
      disabled={{@c.disabled}}
      aria-pressed={{if @c.voted "true" "false"}}
      aria-label={{@c.ariaLabel}}
      title={{@c.blockedReason}}
      {{on "click" @c.toggleVote}}
      {{on "animationend" @c.clearAnimation}}
    >
      <svg class="fyers-idea-vote__arrow" viewBox="0 0 24 24" aria-hidden="true" focusable="false">
        <path d="M12 20V5" />
        <path d="M5.5 11.5L12 5l6.5 6.5" />
      </svg>
      <span>{{@c.label}}</span>
      <span class="fyers-idea-vote__count" aria-hidden="true">· {{@c.count}}</span>
    </button>
    <span class="sr-only" aria-live="polite">{{@c.announcement}}</span>
  </div>
</template>;

export default class FyersIdeaVote extends Component {
  @service currentUser;

  @tracked loading = false;
  @tracked announcement = "";
  @tracked target = null;
  // "animate-up" | "animate-down" | "". Part of the button's class binding,
  // so Glimmer re-rendering the class never wipes it mid-animation.
  @tracked animation = "";

  get placement() {
    const value = settings.vote_placement;
    if (value === "beside_category") {
      return "beside";
    }
    if (value === "below_title") {
      return "below";
    }
    return "right";
  }

  // Runs once the anchor is in the page. Hides the native vote box (via a
  // body class) and finds the category row to move the button into.
  setup = modifier((anchor) => {
    const active = ["fyers-idea-vote-active"];
    if (settings.hide_native_header_vote) {
      active.push("fyers-idea-vote-hide-header");
    }
    document.body.classList.add(...active);

    let placed = null;
    if (this.placement !== "below") {
      next(() => {
        if (this.isDestroying || this.isDestroyed) {
          return;
        }
        const title = anchor.closest("#topic-title") || document;
        let row = null;
        for (const selector of CATEGORY_ROW_SELECTORS) {
          const found = title.querySelector(selector);
          if (found) {
            // A category badge was found: use its parent row.
            row = found.classList.contains("badge-category__wrapper")
              ? found.parentElement
              : found;
            break;
          }
        }
        if (row) {
          placed = `fyers-idea-vote--${this.placement}`;
          row.classList.add("fyers-idea-vote-row");
          document.body.classList.add(placed);
          this.target = row;
        }
      });
    }

    return () => {
      document.body.classList.remove(...active);
      if (placed) {
        document.body.classList.remove(placed);
      }
    };
  });

  get topic() {
    return this.args.outletArgs?.model;
  }

  get categoryMatches() {
    const topic = this.topic;
    const ids = (settings.vote_categories || "")
      .split("|")
      .map((id) => parseInt(id, 10))
      .filter(Boolean);

    if (ids.length) {
      return ids.includes(topic?.category_id);
    }

    const normalise = (name) => (name || "").trim().toLowerCase();
    return (
      normalise(topic?.category?.name) ===
      normalise(settings.fallback_category_name)
    );
  }

  get eligible() {
    return Boolean(this.topic?.id && this.topic.can_vote && this.categoryMatches);
  }

  get voted() {
    return this.topic?.user_voted === true;
  }

  get count() {
    return Number(this.topic?.vote_count) || 0;
  }

  // Mirrors the native vote button. The server still has the final say.
  get blockedReason() {
    if (this.voted || !this.currentUser) {
      return null;
    }
    if (this.topic.closed) {
      return i18n(themePrefix("fyers_idea_vote.closed"));
    }
    if (this.currentUser.vote_limit === 0 || this.currentUser.votes_exceeded) {
      return i18n(themePrefix("fyers_idea_vote.limit_reached"));
    }
    return null;
  }

  get disabled() {
    return this.loading || Boolean(this.blockedReason);
  }

  get label() {
    return i18n(themePrefix(this.voted ? "fyers_idea_vote.voted" : "fyers_idea_vote.vote"));
  }

  get ariaLabel() {
    return (
      this.blockedReason ||
      i18n(
        themePrefix(this.voted ? "fyers_idea_vote.aria_voted" : "fyers_idea_vote.aria_vote"),
        { count: this.count }
      )
    );
  }

  get buttonClass() {
    return [
      "fyers-idea-vote__button",
      this.voted ? "is-voted" : "",
      this.animation,
    ]
      .filter(Boolean)
      .join(" ");
  }

  get colorStyle() {
    const color = /^#[0-9a-f]{3,8}$/i.test(settings.voted_color || "")
      ? settings.voted_color
      : "#101F9B";
    return `--fyers-vote-color: ${color}`;
  }

  @action
  async toggleVote() {
    if (!this.currentUser) {
      if (this.topic.closed || this.topic.archived) {
        return;
      }
      // Same flow as the native button: save intent, show login, vote after.
      return deferAnonymousAction(this, "vote_topic", { topic_id: this.topic.id });
    }

    if (this.disabled) {
      return;
    }

    const topic = this.topic;
    const wasVoted = this.voted;
    this.loading = true;

    try {
      const result = await ajax(wasVoted ? "/voting/unvote" : "/voting/vote", {
        type: "POST",
        data: { topic_id: topic.id },
      });

      // Tracked fields: the plugin registers them with addModelField.
      topic.vote_count = result.vote_count;
      topic.user_voted = !wasVoted;
      this.currentUser.votes_exceeded = !result.can_vote;
      this.currentUser.vote_limit = result.vote_limit;
      this.currentUser.votes_left = result.votes_left;

      this.announcement = i18n(
        themePrefix(wasVoted ? "fyers_idea_vote.announce_unvoted" : "fyers_idea_vote.announce_voted"),
        { count: this.count }
      );
      this.animation = wasVoted ? "animate-down" : "animate-up";
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }

  // Clear the class when the bounce ends so the next click can replay it.
  @action
  clearAnimation() {
    this.animation = "";
  }

  <template>
    {{#if this.eligible}}
      <span class="fyers-idea-vote-anchor" hidden {{this.setup}}></span>
      {{#if this.target}}
        {{#in-element this.target insertBefore=null}}
          <VoteButton @c={{this}} />
        {{/in-element}}
      {{else}}
        <VoteButton @c={{this}} />
      {{/if}}
    {{/if}}
  </template>
}
