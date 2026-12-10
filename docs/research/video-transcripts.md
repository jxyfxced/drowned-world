# Learning from videos fast: transcript + key moments (A-AI, 2026-12-10)

Brother A: "instead of watching full videos, find key moments; find a free transcript/summary site, quick, unlimited".

**Use YouTube's own "Show transcript" in the built-in browser.** Free, no sign-up, no limit, ~5 s per video.
Tested 2026-12-10; the outside sites failed:
- youtubetotranscript.com: bot check page (we never get past bot checks).
- youtube-transcript.io: asks to log in.
- Direct caption fetch (`captionTracks[].baseUrl`): comes back empty now.

## How (built-in browser, `javascript_tool` on the watch page)
```js
document.querySelector('#expand')?.click();
await new Promise(r => setTimeout(r, 800));
[...document.querySelectorAll('button')].find(x => /transcript/i.test(x.innerText || x.getAttribute('aria-label') || ''))?.click();
await new Promise(r => setTimeout(r, 3000));
[...document.querySelectorAll('ytd-transcript-segment-renderer, transcript-segment-view-model')]
  .map(s => s.innerText.replace(/\s+/g, ' ').trim()).join('\n')
```
Each line starts with its time ("0:07 7 seconds ...").

## Key moments, not the whole video
1. Read the chapters first (description lines "m:ss Title", or the chapter list under the player).
2. Skim the transcript for the words of the question (boss, shop, first 5 minutes, night...).
3. Seek only there: `document.querySelector('video').currentTime = <seconds>` and take 1-2 screenshots.
4. Notes in our own words in docs/research (never paste the transcript; quotes under 15 words).
