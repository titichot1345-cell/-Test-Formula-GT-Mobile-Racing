# Experimental settings

All are GAME PARAMETER values in test-physics.mjs, not F1 specifications. I1 describes the API only.

| Name | Value | Definition | Confidence | Calibration and test |
|---|---|---|---|---|
| step | 1/120 s | duration / 240 | fixture | Compare final rest height after 2 s |
| gravity Y | −9.81 m/s² | Δvy / Δt in free fall | fixture | Confirm a drop from 2 m settles |
| sphere radius | 0.30 m | expected centre Y − floor Y | fixture | Absolute centre error < 0.01 m, vertical speed < 0.01 m/s |
