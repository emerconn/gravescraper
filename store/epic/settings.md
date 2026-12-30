# The game on the Epic Games Store: what goes where

Everything on Epic's page is typed or uploaded by hand in the developer portal: <https://dev.epicgames.com/portal>. The builds come from every release (`notes/releases.md`) and from `scripts/upload.sh epic`.

## The five keys for the upload

All five are secrets of the repository (Settings, Secrets and variables, Actions), because everybody can read this repository.

| Secret | Where in the portal |
|---|---|
| `EPIC_ORG_ID` | Organization in the menu on the left, tab Settings, General Settings: Organization ID |
| `EPIC_PRODUCT_ID` | the product, Product Settings, tab SDK Download and Credentials, further down under EOS SDK Credentials: Product ID |
| `EPIC_BPT_CLIENT_ID` | the product, Product Settings, tab BPT credentials: BPT Client ID. Not the clients under SDK Credentials: the upload refuses such a client |
| `EPIC_BPT_CLIENT_SECRET` | the same tab: BPT Client Secret |
| `EPIC_ARTIFACT_DEV_ID` | the product, Epic Games Store, Artifacts and Binaries, the name of the game, Edit Details: Artifact ID |

`gh secret set EPIC_PRODUCT_ID --repo emerconn/gravescraper` asks for a value and shows no letter of the value.

Epic makes the artifact together with the offer, so the offer has to be there first. Only an owner, an admin or a person with the role Store sees the keys.

## After every upload

Players only get the new version after three steps by hand, and no tool can take a step for the user:

1. **Epic Games Store, Artifacts and Binaries**, the game: set the two new builds to active (`0.5.0-windows` and `0.5.0-mac`).
2. At each build **Manage Platforms**: Windows for the one, Mac for the other. Then the kind of update: **Bugfix** goes out without a check by Epic. A **minor update** and a **major update** wait for Epic, and a major update needs a text about what is new.
3. Publish.

Do this right after the release, for all stores: only the same version plays together.

The upload tool has a command for the labels, but Epic doesn't support the command for self-service developers (Epic's guide to BuildPatchTool 1.8.8, 2026-12-30).

## Keys for friends, before the game is on sale

From Epic's guide (2026-12-30), not tried yet:

1. The offer is there, and both builds are active in Dev, each with a platform.
2. **Product Settings, Player Groups**: a group with the Epic account ID of each friend, and access to Dev. Without the group a key from Dev only works for members of the organization. Brand Review is only for games with Epic Account Services, and the game has none.
3. **Epic Games Store, Access Keys, Generate Keys**: Dev, the offer, purpose Testing, one key for each friend.
4. The friend redeems the key in the Epic launcher.

Keys for the press only work once the offer is live.

## The pictures

`node store/make.mjs epic` draws the pictures in this folder, in Epic's sizes (Storefront Media Guide, 2026-12-30).

| Picture | Where in the portal | Needed? |
|---|---|---|
| `product_logo.png`, 960x540 | Epic Games Store, Store Settings, Product configuration, Product details | yes |
| `product_icon.png`, 512x512 | Epic Games Store, Store Settings, Product configuration: Product icon | the form asks for the icon |
| `offer_landscape.jpg`, 2560x1440 | Offers, the game, Images: general image, and the same as library image | yes |
| `offer_portrait.jpg`, 1200x1600 | the same place | yes |
| `screenshots/`, 1920x1080, in the order of the numbers, and later a video | Pages, Product home, Media carousel, and one picture for About | one at least, five recommended |
| `social.jpg`, 1200x1200 | Pages, Product home, Social preview | no |

- **Offer pictures have to suit children of 7 to 10**, because everybody sees the pictures in the store: no blood, and only the picture and the name of the game. So the zombies there wear dark cloth instead of wounds, and the name has no blood.
- **Everything on the page of the game has to suit children from 12 on** ("Teen"): text, screenshots, video. The screenshots for itch.io are far too bloody for that, so `store/shots.gd` has six scenes in which the shots miss (moments 2 to 7).

## The questions about the product

| Question | Answer (2026-12-30) |
|---|---|
| Short description, at most 280 characters | Gravescraper is a first-person zombie shooter made of hard little blocks, hard light and a great deal of blood. Start on a rooftop with a pistol. Climb through cathedrals, morgues, nightclubs and oil rigs, alone or with up to three friends. Every run is a new tower. |
| Epic First Run | No |
| Purchases inside the game | No, until the game sells something |
| User-Generated Content | No: players make nothing that other players see |
| Store page in other languages | No |
| Online play between all PC stores | Yes, with the same code in every store |
