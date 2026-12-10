# Asset guide (Block City)

## 1. Get free models (CC0)
- Open kenney.nl/assets and quaternius.com in your phone browser.
- Pick 3D packs: Car Kit, City Kit. Check the license text on each page (usually CC0 = free to use).

## 2. Prepare
- Extract the zip with a file manager. Keep only **.glb** files (small, single file each).
- Rename: car_sedan.glb, car_sport.glb, car_truck.glb, car_bike.glb (no spaces, lowercase).
- Cars must face -Z (front forward) and be about 4 m long. If a car is too big or small, resize it in a free editor (Blockbench runs in the browser) before exporting as .glb.

## 3. Add to the project
- Put the .glb files into assets/models/ inside blockcity.zip (unzip, copy files, zip again so project.godot is at the zip root).
- Upload with gtabox menu 1, watch with menu 3, install with menu 2.

## 4. What happens
- If a car model exists, the game shows it instead of the box car. Physics and wheels stay the same.
- No model file = the built-in blocky car is used. Nothing breaks.

## Tips for a 2GB phone
- Keep each model under 2 MB and under ~10,000 triangles.
- More/bigger assets = more RAM use = possible lag or crash.
