# Dorm Party Popcorn Maker — AME 310 Thermodynamics Simulator

Interactive MATLAB simulator and game modeling a closed-transient Dash popcorn maker (850 W, ~6-quart dome) with an added under-plate thermostat controller.

## How to Run
1. Open MATLAB and set your Current Folder to this repository folder.
2. In the Command Window, run:
   ```matlab
   DormPartyPopcornApp
   ```

## Files
- `DormPartyPopcornApp.m` — Main interactive MATLAB UI (`Main Menu`, `Dorm Party Game`, `Free Play`, and `Compare Cases`).
- `popcornModel.m` — Closed-transient two-node ODE model (`T_air`, `T_kernel`, ideal-gas pressure, popping/burning kinetics, thermostat control, and First Law energy balance).
- `dormChallenges.m` — 4 dorm party scenarios and engineering pass/fail grading.
- `drawPopper.m` — Animated closed-dome popcorn maker visualization.
- `plotResults.m` — Live temperature, popping/pressure, energy balance, and comparison plots.
