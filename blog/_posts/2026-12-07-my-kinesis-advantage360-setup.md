---
title: My Kinesis Advantage360 Setup
date: 2026-12-07
author: Andrew McKnight
layout: post
tags: tech hardware
abstract: How I use my Kinesis 360 to my advantage.
---

I bought a Kinesis Advantage360 as soon as it became generally available.

I had run a Kinesis Freestyle 2 for about 6 years prior. I was already hooked on a split layout. Moving back to a laptop or otherwise single keyboard invites wrist discomfort in a matter of hours. Aside from ergonomics, I recall how first using the split keyboard improved my touch typing for the middle alphanumeric keys, for which I'd apparently built a habit since youth of reaching for with the wrong hand. It took about a week of suppressing the urge to reach for the Y key with my left hand, e.g.

But moving to a concave ortholinear layout was a more painful neuromotor retraining process. A picture is worth a thousand words (and when you're relegated to 40 WPM, that matters even more, haha):

{% include blog-post-image.html source="monkeytype-kinesis-wpm.png" alt="Crawling out of a deep dark WPM/accuracy hole with the new keyboard layout. Source: https://monkeytype.com" caption="Crawling out of a deep dark WPM/accuracy hole with the new keyboard layout. Source: [monkeytype.com](https://monkeytype.com)" %}

So, it was a few painful weeks, and there are still a few long-tail things I get caught up in, but it's mostly all good now.

Mostly.

See that latest dip?

I recently tore some ligaments in my right thumb, which is now in a cast up to just below my elbow. So typing sucks again.

But, I've managed to work around some of the deficits with the Kinesis' reprogrammability. And aside from the following changes to how I type, I've also leaned fully into Claude `/voice` mode and Siri dictation, which I'd already been ramping up on. This just provided a strong forcing function to complete the transition. I have Opinions on dictation software that I'll save for another blog post.

Here's my default thumb cluster configuration:

<table>
	<tr>
		<td style="border:0px; vertical-align:top">
{% include blog-post-image.html source="kinesis-left-thumb-cluster.jpg" alt="Left thumb cluster: Backspace (which is really “Space” but the Kinesis only came with one Space key which is on the right thumb cluster), a #*@! key for Delete, ⌘, ⌥, ^ and the trashfire key for “Hyper 1”." %}
		</td>
		<td style="border:0px; vertical-align:top">
{% include blog-post-image.html source="kinesis-right-thumb-cluster.jpg" alt="Right thumb cluster: ⌥, ⌘, ^, the Sentry key for “Hyper 2”, Enter and Space." %}
		</td>
	</tr>
</table>

But now that my thumb is stuck outwards at a weird angle, my right thumb cluster just gets continuously mashed while I type. So, I reprogrammed it to disable all its keys. Now I can freely mash them without worrying I'm accidentally scaling my server deployments by 100x or dropping my production db tables in a focused terminal window.

# Attention: Deficit Hyperkey-programming Disorder

I think I've even improved thumb cluster programming a bit. See those awesome Sentry keycaps? (Courtesy of the [2024 Spectivus employee gift](https://sentry.design/blog/the-sentry-keyboard)!) Those were set as "hyper" keys, the left one was equivalent to ⌘ ⌥ ^ and the right was ⇧ ⌘ ⌥. However, that's not an exhaustive set; just the most common ones in my workflows.

But now I need trashfire to act as Return. So I lost hyperkeys altogether. Reprogramming to the rescue again! The Kinesis has multiple Fn layers. So, I've mapped them thusly: fn+⌘ = ⌥ ^ (everything on the thumb cluster except ⌘ and likewise for fn+⌥ and fn+^). Fn+trashfire is all thumb cluster modifiers: ⌘ ⌥ ^. Then, I can simply combine each with ⇧ to get the full range of combinations.

Here's the source containing the Kinesis textual description of the current programming:

{% include gist-embed.html url="https://gist.github.com/armcknight/fa235f50bb5120607a0324e6aa84cda4" %}

And another neuronal rewire: I learned I only ever hit the spacebar with my right thumb. So my left thumb has had to pick up the slack, both on the Kinesis as well as laptop keyboards. I don't know what's gonna happen when the right thumb gets back and sees left thumb squatting in its flat. It could get ugly.

And, I'll need to figure out what to use trashfire and Sentry for going forward, because I prefer this new pattern I've got going. Send me your suggestions!
