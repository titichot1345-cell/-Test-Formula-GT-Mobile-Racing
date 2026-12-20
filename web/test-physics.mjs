import assert from 'node:assert/strict';
import RAPIER from '@dimforge/rapier3d-compat';

// Exercise WASM separately. The existing driving loop still owns car movement.
await RAPIER.init();
const world = new RAPIER.World({ x: 0, y: -9.81, z: 0 });
try {
  world.timestep = 1 / 120;
  world.createCollider(RAPIER.ColliderDesc.cuboid(5, 0.5, 5).setTranslation(0, -0.5, 0));
  const body = world.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(0, 2, 0));
  world.createCollider(RAPIER.ColliderDesc.ball(0.3), body);
  for (let i = 0; i < 240; i++) world.step();
  assert(Math.abs(body.translation().y - 0.3) < 0.01);
  assert(Math.abs(body.linvel().y) < 0.01);
  console.log('PASS Rapier gravity and ground contact');
} finally {
  world.free();
}
