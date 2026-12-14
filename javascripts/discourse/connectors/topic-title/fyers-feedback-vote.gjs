import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { on } from "@ember/modifier";
import didInsert from "@ember/render-modifiers/modifiers/did-insert";
import willDestroy from "@ember/render-modifiers/modifiers/will-destroy";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import getURL from "discourse/lib/get-url";
import { settings } from "virtual:theme";

function topicFromArgs(args) {
  return args?.outletArgs?.model || args?.model;
}

function isEligibleTopic(args) {
  const topic = topicFromArgs(args);
  const categoryName = topic?.category?.name || topic?.category_name || "";
  const configuredCategory = (
    settings.feedback_category_name || "Feedback & Feature Requests"
  ).trim().toLowerCase();

  return Boolean(
    topic?.id &&
    topic?.is_post_voting &&
    categoryName.trim().toLowerCase() === configuredCategory
  );
}

export default class FyersFeedbackVote extends Component {
  @service currentUser;

  @tracked postId = null;
  @tracked count = 0;
  @tracked voted = false;
  @tracked loading = true;
  @tracked ready = false;

  element = null;
  destroyed = false;

  static shouldRender(args) {
    return isEligibleTopic(args);
  }

  get topic() {
    return topicFromArgs(this.args);
  }

  get buttonDisabled() {
    return !this.ready || this.loading || !this.currentUser;
  }

  @action
  setup(element) {
    this.element = element;
    this.loadVotingData();
  }

  @action
  cleanup() {
    this.destroyed = true;
    this.element = null;
  }

  async loadVotingData() {
    try {
      const data = await ajax(getURL(`/t/${this.topic.id}.json`));
      if (this.destroyed) {
        return;
      }

      const firstPost = data?.post_stream?.posts?.find(
        (post) => post.post_number === 1
      ) || data?.post_stream?.posts?.[0];

      if (!firstPost?.id) {
        this.ready = false;
        return;
      }

      this.postId = firstPost.id;
      this.count = Number(firstPost.post_voting_vote_count) || 0;
      this.voted = firstPost.post_voting_user_voted_direction === "up";
      this.ready = true;
    } catch (error) {
      popupAjaxError(error);
      this.ready = false;
    } finally {
      if (!this.destroyed) {
        this.loading = false;
      }
    }
  }

  async clickVote() {
    if (this.buttonDisabled || !this.postId) {
      return;
    }

    const previousVoted = this.voted;
    const previousCount = this.count;
    const nextVoted = !previousVoted;

    // Optimistic UI; roll back if the plugin rejects the request.
    this.voted = nextVoted;
    this.count = Math.max(0, previousCount + (nextVoted ? 1 : -1));
    this.loading = true;

    try {
      if (nextVoted) {
        await ajax("/post_voting/vote", {
          type: "POST",
          data: { post_id: this.postId, direction: "up" },
        });
      } else {
        await ajax("/post_voting/vote", {
          type: "DELETE",
          data: { post_id: this.postId },
        });
      }

      this.playArrowAnimation(nextVoted);
    } catch (error) {
      this.voted = previousVoted;
      this.count = previousCount;
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }

  playArrowAnimation(voted) {
    const button = this.element?.querySelector(".fyers-feedback-vote__button");
    if (!button) {
      return;
    }

    button.classList.remove("animate-up", "animate-down");
    void button.offsetWidth;
    button.classList.add(voted ? "animate-up" : "animate-down");
  }

  <template>
    <div
      class="fyers-feedback-vote"
      {{didInsert this.setup}}
      {{willDestroy this.cleanup}}
    >
      <button
        type="button"
        class={{if this.voted "fyers-feedback-vote__button is-voted" "fyers-feedback-vote__button"}}
        disabled={{this.buttonDisabled}}
        aria-pressed={{this.voted}}
        aria-label={{if this.voted "Remove your vote" "Vote for this suggestion"}}
        {{on "click" this.clickVote}}
      >
        <svg class="fyers-feedback-vote__arrow" viewBox="0 0 24 24" aria-hidden="true" focusable="false">
          <path d="M12 20V5" />
          <path d="M5.5 11.5L12 5l6.5 6.5" />
        </svg>
        <span>{{if this.voted "Voted" "Vote"}}</span>
        <span class="fyers-feedback-vote__count">· {{this.count}}</span>
      </button>
    </div>
  </template>
}
