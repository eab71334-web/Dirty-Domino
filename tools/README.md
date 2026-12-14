Sabak tooling used to make the football assets (needs the Sabak engine build):

- `charexport` (FOOTBALL=1 env var = athletic young adults, no layers): `FOOTBALL=1 ./charexport OUT 6 33 1`
- `animexport`: `./animexport OUT.glb run.bvh ... football.anim` (`.anim` files hold Sabak animation-script clips)
- `football.anim`: 27 scripted clips (kicks, passes, volley, trap, header, slide tackle, fall, goalkeeper ready/dive/catch/throw, throw-in, celebrations, disappointed, clap, stretches, warm-ups)
- then `strip.py` to drop hair strands and shrink the glTF.
