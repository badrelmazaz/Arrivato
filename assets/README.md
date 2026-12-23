# Assets

The Arrivato mark and the pictures that show the app, in one place.

| File | What it is | Used by |
| --- | --- | --- |
| `logo.svg` | The mark on its teal square: a white letter A with an amber dot, a stop, for its crossbar. | The top of the README, and the website in `site/` as its icon, next to its name and at its foot. |
| `social-preview.svg` | The mark on a 1280 by 640 teal card. | The source of the picture below. |
| `social-preview.png` | The same card as a picture. | Uploaded by hand under the repository's Settings, General, Social preview. GitHub shows it when the repository link is shared. The website uses the same file when a link to it is shared. |
| `screenshots/*.png` | Three screens of the app: the stops, a new stop, and the "Get off now" alert. | The README and the home page of the website. Taken in the iPhone 18 Pro simulator, with made-up stop names. |

The app's own icon is not here. Xcode builds it from `Arrivato/AppIcon.icon`, an Icon Composer document, and it has to stay inside the app folder. It is drawn from the same two shapes as `logo.svg`:

- the letter: a rounded stroke 104 wide through (288, 772), (512, 272) and (736, 772) on a 1024 grid;
- the dot: a circle of radius 62 at (512, 664), colour `#FFC83D`;
- the teal: from `#118089` at the top to `#056670` at the bottom.

When the mark changes, change `Arrivato/AppIcon.icon`, `logo.svg`, `social-preview.svg`, the two shapes in `site/layouts/_partials/header.html` and the numbers in `Arrivato/Views/TrackMark.swift` together, export `social-preview.png` again at 1280 by 640, and upload it again.
