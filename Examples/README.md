# Example projects

Each subfolder is a separate Godot 4.7.2 project. Copy one complete folder to writable storage, select its `project.godot` in the project manager, open `main.tscn` and press Play. Godot rebuilds the temporary `.godot` directory on import. The original SVG illustrations, animation frames and 3D model are included.

## FirstScene

Tap or click to turn the kite by 45 degrees and print its angle. Open `kite.gd` to inspect signal emission and the connected method. Change `Kite`'s position in the inspector, save, reopen the project and check the new position.

## Skyline

Hold a direction and tap jump with another finger near each rooftop edge. Collect all six sparks. Falling returns you to the most recent spark. Jump again after the finish to replay. Use A/D or the left and right arrows to move and W, up or Space to jump. Select `Runner` in the scene tree to explore the capsule collider, animation clips and buffered jump logic.

## Sparring

Approach the other fighter, tap the lightning bolt to strike and use the down arrow to duck an incoming punch. Five hits end the match. Tap strike again to restart. Use A/D to move, S to crouch, W to jump and X or Space to strike. The arrow keys work too. Open `fighter.tscn` for hitboxes and hurtboxes and `fighter.gd` for the state transitions.

## Observatory

Watch the imported rotor turn and the ball bounce on a lit platform. Let the ball settle and tap, click or press Enter to bounce it again. Inspect `Kinetic` for the imported animation and `Gem` for the physics material. The generator in [rotor.py](../tests/projects/rotor.py) can reproduce the GLB using Python's standard library.

See [test coverage](../tests/projects/README.md) for the desktop checks and remaining iPad validation.
