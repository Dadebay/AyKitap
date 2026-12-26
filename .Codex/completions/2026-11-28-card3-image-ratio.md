# Card 3 image ratio

- The screenshot shows a `card_3` collection inside a horizontal row. On phones its widget is 320 × 350 logical pixels, so the visible card ratio is 32:35 (about 0.914:1).
- `NetworkCoverImage` uses `BoxFit.cover`, so uploaded artwork with a different ratio is cropped to fill that frame. A 960 × 1050 pixel image is a suitable 3× export.
- The standalone `card_3` variant is 380 logical pixels tall and uses the available screen width minus 40 pixels of horizontal padding; its ratio depends on screen width.
