# Case File 1: Confusion

Threadcount Software built `threadcount-render` years ago as an
internal-only library, never meant to touch a public registry. Nobody
ever pinned it with a hash, and the CI pipeline's pip command quietly
grew an `--extra-index-url` pointing at a public mirror "just in case
a transitive dependency needs it."

Nobody noticed that pip doesn't care which index a maintainer *meant*
to trust — it just takes the highest version number it can find,
wherever that is. Publish `threadcount-render` under a higher version
number on the public side, and the next CI run installs it instead,
running whatever install step comes with it, as the CI's own service
account.

The audit note on this one is short: "We trusted a name. Names are
free." Case File 2 is next in the queue.
