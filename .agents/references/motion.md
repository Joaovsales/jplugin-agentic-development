# UI motion

Which tool to use for UI motion once a project's `DESIGN.md` § Motion allows it.
That rule is still the bar to meet: motion has a purpose, honours
`prefers-reduced-motion`, and never carries meaning on its own. Video and motion
graphics go through HyperFrames, not this page.

## Default: the `motion` package

When the project can take a runtime dependency, use
[Motion](https://motion.dev) (`npm i motion`, formerly Framer Motion). Import the
smallest entry that covers the need. Sizes are minified and gzipped, measured
on `motion` 15.0.3 with esbuild bundling only the named imports (React
excluded):

| Need | Import | gzip |
| --- | --- | --- |
| Tween or keyframes on the compositor | `animate` from `motion/mini` | 3.3 KB |
| A spring with a fixed duration | the above plus `type: spring` (`spring` from `motion`) | 5.0 KB |
| Scroll-linked or in-view effects | `scroll`, `inView` from `motion` | 4.1 KB |
| A spring that follows a gesture's velocity (drag release, snap back), stagger, sequences | `animate` from `motion` | 31 KB |
| Layout (FLIP) transitions, shared elements, reflow on enter or exit | `animateLayout` from `motion` | 34 KB |
| React components, `AnimatePresence`, gestures | `motion`, `AnimatePresence` from `motion/react` | 59 KB |

Never quote the whole UMD bundle's size (`motion/dist/motion.js`, about 72 KB)
for a page that imports one function. To re-measure after a version bump, put
the row's import in `x.js` and run
`npx esbuild x.js --bundle --minify --format=esm --external:react --external:react-dom --external:react/jsx-runtime | gzip -9 | wc -c`.

## Where the platform stops

`motion/mini` and a spring passed as `type` compile to a WAAPI animation with a
`linear()` easing: a fixed function of time, which the browser can do too. It
can't take in the velocity a gesture had when it was released, which a
dismissible sheet or a snap-back depends on. Motion's full `animate` runs the
spring in JavaScript and starts it from the current velocity. Layout transitions
are the other gap: by hand they need `getBoundingClientRect` snapshots,
inverted transforms and a manual exit phase, which `animateLayout` handles.

## Fallback: the platform

When the project can't take a dependency, use the browser:

- `linear()` easing for springs with a fixed duration
- the Web Animations API (`element.animate`) for tweens and keyframes
- View Transitions for page and state changes
- `offset-path` for motion along a path

A velocity-following spring then needs hand-written integration code. Say so in
the slice's handover instead of approximating it with a fixed curve.
