# RES-006: Warang snap format and growth

Created: 2026-12-04 (Asia/Manila)
Revision: 1
Status: Draft for Len's review
Builds on: `features/FEAT-008-in-app-camera.md` (approved), `research/RES-003-social-app-video-ads.md`, `research/RES-004-in-app-camera-instants.md`, `research/RES-005-tagline.md`

Yes, Warang should adopt a signature square snap, but the identity should live in a square photo inside a fixed clay "tatak" frame with a place stamp, not in a rule that throws pixels away.
The evidence is consistent: formats people recognise are carried by the border and the artifact (Instax, 4-cut photobooth strips, TikTok's watermark, BeReal's dual frame), while hard aspect-ratio rules get worked around and eventually relaxed (Instagram in 2015 and 2025, BeReal, Twitter).
A square crop is also a far heavier constraint for Warang than it ever was for Instagram, because phone cameras shoot 3:4, so every single capture gets cropped, and travel subjects (towers, waterfalls, churches, group shots) are exactly the ones that suffer.
The recommended "Warang snap" is therefore square everywhere the user sees it, stored non-destructively as the full 3:4 original plus a crop offset, and exported as a 4:5 polaroid-style card, a 9:16 Story card, a clean square for chats, and a transparent stamp sticker.
The snap only becomes marketing once it can leave the phone, so the highest-value growth move after FEAT-008 is a small, private-by-default share-out feature rendered fully on the device; the one public share-to-install figure (Hevy, self-reported) is +42% shares and +12% installs within 8 weeks of adding direct Stories sharing.
The Philippine context strengthens the case: stamp passports and sticker planners are a live collecting habit, booth culture already pays for fixed branded frames, and the police tell Filipinos every holiday to post only after coming home, which Warang can turn into a feature ("I-share pag-uwi").
What remains unknown is whether a branded frame measurably lifts reshares or installs, and how Filipino Android users react to a square-only camera; neither has published data, so both should be tested cheaply rather than assumed.

## Hard square rules won launches and then lost to real photos

Constraints are good at making a product recognisable and at creating launch buzz.
Instagram said in 2015 that **"Square format has been and always will be part of who we are"**, and the square was chosen because it fit any screen and evoked the Polaroid ([Instagram](https://about.instagram.com/blog/announcements/introducing-landscape-and-portrait-formats-on-instagram); [PetaPixel](https://petapixel.com/2015/08/28/heres-why-instagram-chose-to-break-the-frame/)).
Dispo's "develop next morning" rule took it to **1M downloads and #1 free in its relaunch week** ([Wikipedia: Dispo](https://en.wikipedia.org/wiki/Dispo)).
BeReal's front-plus-back frame was distinctive enough that Instagram and TikTok cloned it within months of its 2022 peak ([Wikipedia: BeReal](https://en.wikipedia.org/wiki/BeReal)).

The cost shows up the moment users care about the cropped part.
By 2015, **nearly one in five Instagram posts was not square**, mostly photos padded with white bars to escape the crop, about 14M a day ([Instagram](https://about.instagram.com/blog/announcements/introducing-landscape-and-portrait-formats-on-instagram); [PetaPixel](https://petapixel.com/2015/08/28/heres-why-instagram-chose-to-break-the-frame/)).
In January 2025 Instagram replaced its square profile grid with taller tiles, and Adam Mosseri called square crops of vertical phone photos **"pretty brutal"** while calling the square "the heritage of Instagram" ([PetaPixel](https://petapixel.com/2025/01/23/instagram-swaps-square-profile-grids-for-rectangles/)).
In May 2025 it added native 3:4 uploads because 3:4 is the default phone camera ratio and the most common photo shape ([PetaPixel](https://petapixel.com/2025/05/29/instagram-finally-adds-support-for-34-aspect-ratio-photos); [BetaNews](https://betanews.com/2025/05/30/instagram-announces-support-for-the-most-commonly-used-photo-aspect-ratio)).
Removing the constraint hurt too: photographers who had planned square grids protested that their work was "now all for nothing" ([PetaPixel](https://petapixel.com/2025/01/23/instagram-swaps-square-profile-grids-for-rectangles/)).
The lesson for a small app is to decide the format once and store data so that a later change needs no migration.

Twitter gives the cleanest measure of how much a constraint really binds.
Only **9% of English tweets hit 140 characters**, and after the move to 280 only 1% hit the new limit ([TechCrunch](https://techcrunch.com/2017/11/07/twitter-officially-expands-its-character-count-to-280-starting-today/?ncid=rss)).
Instagram's square bound about 20% of posts.
A square-only Warang camera would bind close to 100% of captures, because the sensor delivers 3:4 and a centred square keeps 75% of the frame.
That is a much heavier rule than either precedent, and it lands on the moments users care most about.

Formats are also easy to copy and do not protect the inventor.
Hipstamatic won Apple's first App of the Year in 2010 with its film look, then lost to Instagram, which absorbed filters and the square, and was down to 6 staff by 2012 ([PetaPixel](https://petapixel.com/2023/03/22/hipstamatic-is-back-to-once-again-challenge-instagram/)).
BeReal's failure mode was not its visual format but its obligation: a daily timed prompt, after which daily users fell from about 15M in October 2022 to about 6M by spring 2023, and the app has since loosened its own rules with bonus posts and unlimited posts during the 2026 World Cup ([Wikipedia: BeReal](https://en.wikipedia.org/wiki/BeReal)).
Warang's square carries no time pressure, which keeps it on the safer side of that line.
Academic work on creativity under constraints is "fragmented and sometimes contradictory" and does not settle the question either way ([Acar et al., Journal of Management](https://repub.eur.nl/pub/111454)), and no study links an aspect-ratio rule to retention.

## The border, not the ratio, is what people recognise

The strongest evidence that a fixed format can sustain a youth business is Instax.
Fujifilm passed **100M Instax cameras and printers in 2025**, and its imaging segment posted record results in early 2026, with film capacity being expanded about 10% ([PetaPixel 2025](https://petapixel.com/2025/04/08/fujifilm-has-sold-100-million-instax-cameras-and-printers-since-1998); [PetaPixel 2026](https://petapixel.com/2026/02/06/fujifilm-posts-record-high-revenue-and-profits/)).
Instax does this with three film shapes (mini, square, wide) under one white-border language, so the border is the brand rather than any single ratio.
Its INSTAX UP! app keeps the framed look when prints become digital ([Fujifilm](https://www.fujifilm.com/us/en/consumer/instax/apps/up)), which is very close to Warang's existing polaroid review.

Filipino Gen Z already pays for exactly this kind of artifact.
Korean-style self-photo booths spread through Metro Manila malls in 2023 and 2024 at **₱200 to ₱400 a session**, with 20 to 30 minute waits at peak at one BGC store, and the session includes a printed 4-cut strip plus digital copies made for TikTok ([ABS-CBN](https://www.abs-cbn.com/news/2024/3/1/photo-booths-regain-popularity-from-gen-zs-and-millennials-1515)).
**Limited K-pop and P-pop frames** are "very well received" and drive repeat visits ([ABS-CBN](https://www.abs-cbn.com/news/2024/3/1/photo-booths-regain-popularity-from-gen-zs-and-millennials-1515)).
What people buy is a fixed frame with a header and footer, a short ritual, and a copy they can post.
A plain square is not distinctive on its own, since Instagram's original format and Instax Square already exist.

Distinctive output style also works as a watermark without a logo.
TikTok's moving watermark made its logo "one of the most recognizable in digital culture", and a leaked Meta document found nearly a third of Reels carried a watermark or border from another platform ([Fast Company](https://www.fastcompany.com/90789485/how-tiktoks-pushy-watermark-boosted-its-brand-and-hurt-instagram)).
Lensa's avatars spread because the output itself was recognisable, lifting downloads from 219K in October to 1.6M in November 2022 ([TechCrunch](https://techcrunch.com/2022/12/01/lensa-ai-climbs-the-app-store-charts-as-its-magic-avatars-go-viral)).
Retro, a private photo journal, exports its recaps with a choice of a **Polaroid-style border**, built for Stories and group chats ([TechCrunch](https://techcrunch.com/2023/12/07/retro-lets-you-create-recaps-of-your-most-memorable-photos-and-send-the-best-ones-as-postcards)).
For Warang, the recognisable unit is therefore square photo plus clay frame plus place stamp, ideally legible at thumbnail size even when the wordmark cannot be read.

## Share-out is the missing loop, and it must stay private by default

Warang today keeps every photo on the phone and has no sharing, which means the snap format cannot market anything yet.
The keepsake apps that grew largest did it through outward-facing artifacts made from private data, not through a social network.
Polarsteps reached **20M travellers in March 2026 with no marketing spend in its first eight years**, growing through trip follow-links, printed Travel Books and auto-made Trip Reels ([Polarsteps](https://www.polarsteps.com/news/20-million-travelers-and-counting-tech-success-story-polarsteps-celebrates-its-fast-growing-community); [Peecho](https://www.peecho.com/blog/polarsteps-success-story-interview)).
Locket reached #1 in the US with one founder TikTok, an original sound and user videos, and no ads or paid influencers ([OMR](https://omr.com/de/daily/locket-social-app-tiktok/)).
Its product is a visual mechanic that films well, which is what Warang's "develop" transition, stamp press and Gala reaction can be.

The only public share-to-install number comes from Hevy, a workout tracker.
After about two weeks of work integrating Meta's direct Sharing to Stories, Hevy reported **shares +42%, installs +12% within 8 weeks, and 31% of all shares going to Instagram or Facebook Stories** ([Meta for Developers](https://developers.facebook.com/success-stories/hevy/)).
The figures are self-reported by Meta and the app, and no k-factor was found for any of the other apps studied, so treat this as a direction rather than a forecast.
Spotify Wrapped shows the ceiling for periodic recaps: about **500M shares in a day in 2025, up 41%**, helped by identity labels such as "Clubs" ([Music Business Worldwide](https://www.musicbusinessworldwide.com/spotify-wrapped-campaign-hit-200m-engaged-users-in-24-hours-a-19-yoy-increase)).
Duolingo found that adding a personality label gave every user something to share, which "significantly boosted share rates" ([Duolingo](https://blog.duolingo.com/year-in-review-behind-the-scenes)).
Strava's transparent "Sticker Stats" sits on top of the user's own Story photo and can only be shared for activities the user has already made visible ([BikeRadar](https://www.bikeradar.com/news/strava-sticker-stats-spring-2025-updates)), a model for a Warang stamp sticker.

Platform rules shape how loud the brand mark can be.
Instagram has limited the reach of Reels carrying other apps' watermarks since February 2021, and in October 2024 Mosseri said only your own logo is fine ([Tubefilter](https://www.tubefilter.com/2021/02/10/instagram-reels-with-tiktok-watermark-less-discoverable/amp/); [Social Media Today](https://www.socialmediatoday.com/news/instagram-clarifies-that-including-your-own-logo-on-a-reel-is-ok/730852/)).
Since April 2026, adding watermarks does not count toward originality, although photos the user took do count as original ([TechCrunch](https://techcrunch.com/2026/04/30/instagram-restricts-reach-of-content-aggregators-in-new-crackdown/)).
Whether a small stamp on a still photo triggers any penalty is unconfirmed, so a frame and stamp that read as decoration are safer than a corner logo, and video exports should carry the brand on an end card only.

Surface sizes decide the export set.
Stories are 9:16, the Instagram feed tops out at 4:5 (1080 by 1350), and since 2025 grid previews crop the edges of square posts, so key elements belong in the centre ([Buffer](https://buffer.com/resources/instagram-grid/); [Kapwing](https://www.kapwing.com/resources/instagrams-new-grid-layout-size-and-dimensions-2025/)).
A square photo with a polaroid border and a taller bottom margin lands naturally at 4:5, so the frame itself can be the feed format with no cropping.
On Android the Stories intent (`com.instagram.share.ADD_TO_STORY`) takes a background of at least 720 by 1280 and an optional sticker, and has required a registered Facebook App ID since January 2023 ([Meta docs](https://developers.facebook.com/docs/instagram-platform/sharing-to-stories/)).
Images cannot carry clickable links, so attribution has to be visual (a handle in the margin) plus a cheap "How did you hear about Warang?" onboarding question and the Play Install Referrer.

## The Philippines rewards stamps, barkada chats and posting pag-uwi

Warang's "tatak" idea matches a live collecting habit.
The National Museum launched a free stamp passport in May 2026 covering its Manila complex and about 18 regional museums, Malacañang's Heritage Mansions ran a collectible Museum Passport in late 2025, and Intramuros sells one for ₱350 ([PhilSTAR L!fe](https://philstarlife.com/geeky/278002-national-museum-nmp-passport); [Manila Bulletin](https://mb.com.ph/2025/11/04/the-museum-passport-malacanang-heritage-mansions-collectible-journey); [WindowSeat.ph](https://www.windowseat.ph/?p=628125)).
Bookstores, stationery shops and museums offer free rubber stamps for journals, often with seasonal designs ([WindowSeat.ph](https://www.windowseat.ph/?p=628125)).
The Starbucks PH planner has run as a sticker-completion ritual since 2004 and still launched with fanfare for 2026 ([NextShark](https://nextshark.com/starbucks-planners-filipinos-obsessed); [GMA](https://www.gmanetwork.com/news/lifestyle/hobbiesandactivities/964572/starbucks-philippines-unveils-2026-planner-other-merch/story)).
Warang's stamps are free, which sidesteps the "pricey status planner" critique while keeping the pleasure of completing a set.
One naming caution: the DFA warned in February 2026 that putting unauthorised stamps on a real passport is punishable ([Manila Bulletin](https://mb.com.ph/2026/02/25/putting-unauthorized-stamps-on-passport-punishable-by-law-dfa)), so "tatak" or "stamp book" is safer than "passport".

Snaps will travel mostly as one slide inside a photo dump or as a picture in a group chat.
Instagram dumps replaced Facebook albums as young Filipinos' "digital scrapbook", curated to look casual ([Inquirer](https://lifestyle.inquirer.net/?p=523913)).
Facebook and Messenger reach far more Filipinos than Instagram, and Android holds about 86% of phones (RES-003; [StatCounter](https://gs.statcounter.com/os-market-share/mobile/philippines)), so the generic Android share sheet into Messenger matters as much as the Instagram Stories button.
A framed square sent to family is a digital "pasalubong", and a light single image costs little prepaid data to send.
Year-end recaps are treated as national news in the PH, as with Spotify Wrapped 2025 coverage ([GMA](https://www.gmanetwork.com/news/lifestyle/hobbiesandactivities/968432/multo-is-most-streamed-song-on-spotify-ph-in-2025-cup-of-joe-is-most-streamed-opm-artist/story)).

Location privacy is a real local norm, not only a policy nicety.
The PNP warns every holiday season against real-time location posts, and in December 2025 advised sharing photos "only after returning home" and not announcing exact dates and destinations ([Manila Bulletin](https://mb.com.ph/2025/12/29/forda-akyat-bahay-pnp-urges-public-to-be-wary-of-posting-new-year-vacation-plan-on-socmed); [Diskurso PH](https://www.diskurso.ph/news/2025/12/30/why-police-say-posting-at-the-moment-updates-online-is-dangerous)).
Big networks strip EXIF from the public copy, but Telegram, email and some WhatsApp modes keep GPS ([DEV Community](https://dev.to/samma1997/which-apps-strip-photo-metadata-the-complete-2026-guide-5ghh)), so Warang must strip metadata itself.
In September 2026 an unsecured Polarsteps feed exposed about 230M photos and videos and about 1B GPS points, from which home addresses could be inferred ([DutchNews](https://www.dutchnews.nl/2026/09/amsterdam-travel-app-leaked-users-personal-data-for-months/)).
Warang's offline-first design, with share cards rendered on the phone and no server copy, is a genuine differentiator worth saying out loud.

Growth tactics that rely on pressure have a poor record.
Lapse forced invites to reach #1 in the US, then lost about 70% of daily downloads within weeks, and Appfigures called the mechanic a dark pattern and iOS-only launch a "cardinal sin" ([Appfigures](https://appfigures.com/resources/insights/20231117/5-lapse-loses-momentum-as-downloads-drop-70)).
Flex culture also draws local criticism ([Inquirer](https://lifestyle.inquirer.net/?p=523913)), so marketing should celebrate cheap, everyday lakad (jeep rides, carinderia, free museum days) more than luxury trips.

## The recommended Warang snap spec

The spec below keeps the founder's idea intact on screen (every snap the user sees is square) while keeping the original so the rule can bend later without a migration.
It assumes FEAT-008's camera plugin, PhotoStore's 2000 px long-edge cap and JPEG quality 85.
Pixel and file-size figures are engineering estimates, not sourced facts, and should be checked on a real device when the viewfinder change is built.

| Part | Recommendation |
| --- | --- |
| Name | "Warang snap" in copy and marketing; never "Polaroid" or "Instax", which are other companies' brands. |
| Capture ratio | Camera captures 3:4 (the sensor default); the viewfinder shows a 1:1 window across the full width with the rest masked by the dark scrims where the controls already sit. |
| Viewfinder change to FEAT-008 | Fit the preview to the screen width instead of `fit: cover`, so the square window maps exactly to sensor pixels; verify preview-to-capture mapping and EXIF rotation on budget Androids. |
| Review | The frozen square develops into the polaroid as FEAT-008 already plans; the user can drag the photo up or down (or sideways for landscape) to reframe inside the square, with no zoom or other editing. |
| What is stored | The full 3:4 original (about 1500 by 2000 px, orientation baked) plus a normalised crop offset (default centre), and a small square thumbnail (about 600 px) for grids; this needs a new column, unlike FEAT-008's no-schema-change plan. |
| Shown in Warang | Always square: map pins, trip pages, stamp book, recaps; the square render is about 1500 by 1500 px, which is 75% of the original. |
| Frame (border) | Off-white clay frame in polaroid proportions: equal thin border on top and sides, deep bottom margin, so photo plus frame is exactly 4:5; at 1080 by 1350 that is a 60 px border, a 960 px square photo and a 330 px bottom margin. |
| Bottom margin content | Handwritten caption (if any), the date, and a small "warang" wordmark at the right; nothing is ever drawn over the photo itself. |
| Place stamp | Clay rubber-stamp mark, slightly tilted, overlapping the photo's lower corner and the border, showing the place at locality level (for example "Intramuros, Maynila") and the stamp's category colour; never coordinates. |
| Gala | Not on the camera or the photo (FEAT-008 C-5); may peek from the Story card's background or a recap card. |
| Export: feed card | 1080 by 1350 JPEG, the framed snap itself; survives the 4:5 feed and keeps key content central for grid crops. |
| Export: Story card | 1080 by 1920 JPEG: framed snap in the upper middle on a clay background coloured from the photo, one brag line ("Ika-12 na tatak"), optional tagline, handle in the bottom safe area. |
| Export: chat | Default is the 1080 by 1350 framed card ("pasalubong snap"); "photo only" gives a 1080 by 1080 square with just the small stamp. |
| Export: sticker | Transparent PNG of the framed snap and stamp, about 640 px wide, for the Instagram Stories sticker slot or the clipboard. |
| Privacy on export | Every export is re-rendered from pixels on the phone (Flutter `RepaintBoundary` to image), so no EXIF or GPS leaves; the original file is never shared; nothing goes to the gallery unless the user taps "Save image" (FEAT-008 C-4 holds). |
| Toggles per export | Show place, show date, show wordmark; all free; same-day snaps get a gentle "I-share pag-uwi?" note. |

## Prioritised recommendations

The order follows effort against expected effect for a solo developer, with nothing that needs a server before the share loop proves itself.

| Priority | Recommendation | Why | Effort |
| --- | --- | --- | --- |
| 1 | Fold the square viewfinder, reframe-on-review and crop-offset storage into the shipped FEAT-008 camera now, as a follow-up change, before real users build up a photo library. | Changing capture after launch means migrating photos, the cost Instagram paid twice. | Small, while the user base is still testers |
| 2 | Write a share-out feature (call it FEAT-009): Android share sheet with the feed card, Story card and photo-only square, rendered on device, EXIF stripped, opt-in per snap. | Without export the format markets nothing; Hevy's +12% installs came from making sharing direct. | Medium |
| 3 | Add the Instagram and Facebook Stories button with a registered Meta App ID, plus the stamp sticker. | 31% of Hevy's shares went to Stories once a direct path existed; IG is the fastest-growing PH platform. | Small after 2 |
| 4 | Film the "develop and stamp press" moment for organic TikTok and Reels from a founder account, following RES-003's hook-testing plan. | Locket's zero-spend launch came from one filmable mechanic and an original sound. | Low cost, ongoing |
| 5 | Ship seasonal and limited stamps and frames on the PH calendar (Pasko, Simbang Gabi, Undas, Sinulog, Panagbenga, summer) plus everyday stamps (cafes, jeep routes, campus spots). | Limited frames drive repeat booth visits, and travel apps need reasons to open between trips. | Small per drop |
| 6 | Build a December "Taon ng Lakad" recap with a Gala-voiced traveller label ("Lakwatserong Maya") and a Story-ready card. | Wrapped-style recaps are the most shared format, and identity labels give every user something to post. | Medium, once a year |
| 7 | Run a paid-gig ambassador pilot at 2 to 3 universities with campus landmark stamp sets, with no invite gates. | Campus spread fits Gen Z; forced invites backfired for Lapse. | Small to medium |
| 8 | Add "Noong araw na ito" local notifications and an Android home-screen widget showing a past snap. | Memory resurfacing and widgets hold users between trips (Day One, Locket), all offline. | Medium |
| 9 | Later, test paid cosmetic frame packs and printed snap cards or mini books through a print partner; keep wordmark removal and stamp completion free. | Prints earn and spread offline (Polarsteps, Retro); pay-to-remove branding and paid completion hurt goodwill. | Medium, needs a partner |
| 10 | Explore digital twins of physical stamps with venues that already give stamps (museums, Intramuros, bookstores). | Matches the passport and free-stamp habit; untested, so start with one venue. | Relationship work |

Avoid a daily timed prompt, forced invites, a public feed, pay-to-remove watermarks, and real-time location on exports.

## Open decisions for Len
Decided 2026-12-04: Len chose "Square look, keep the original", which settles S-1 (A) and S-2 (A).
S-3 to S-7 follow the recommended options unless Len says otherwise.


| ID | Decision | Options | Recommended |
| --- | --- | --- | --- |
| S-1 | What is saved for each snap? | A: full 3:4 original plus crop offset. B: square pixels only. C: both the original and a baked square. | A, because it keeps the square identity while allowing reframing, a future "full photo" export and a change of mind without migration; B is purest but irreversible. |
| S-2 | How strict is the square? | A: square everywhere inside Warang, no other ratio in v1. B: square by default with a "full photo" switch. C: free ratio. | A, because the identity needs one shape and the stored original keeps B open for later if users push back. |
| S-3 | Can the user reframe on the review? | A: drag to reframe within the square, no zoom. B: fixed centre crop. | A, because tall travel subjects suffer most from a blind centre crop, and one drag is not "editing" in FEAT-008's sense. |
| S-4 | How visible is the Warang brand on exports? | A: small wordmark in the bottom margin, on by default, removable free. B: always on. C: off by default. D: removable only with a paid plan. | A, because the frame and stamp already identify the snap and free removal protects goodwill; avoid D. |
| S-5 | What do exports show about place and date? | A: locality-level place and date on, with an "I-share pag-uwi?" note for same-day snaps. B: place hidden by default. C: exact place name. | A, because the stamp is the point of the snap, and the note turns the PNP advice into a Warang habit. |
| S-6 | When does sharing arrive? | A: a share-out feature straight after FEAT-008. B: wait for the December recap. C: stay private-only for now. | A, because every snap made without an export path is a missed share, and on-device rendering keeps the privacy promise. |
| S-7 | What line sits on the Story card? | A: "Bawat lakad, may tatak." B: another RES-005 finalist. C: no tagline, only the handle. | A while it remains the leading candidate, since "tatak" names the stamp on the same card; keep it a toggle so the card still works with C. |

## Conclusion

The founder's instinct is right about the destination and slightly off about the mechanism.
A recognisable Warang snap is worth having, but recognition comes from the whole artifact (square photo, clay frame, tilted place stamp, handwritten margin) appearing the same way in every Messenger thread, Story and photo dump, not from deleting the quarter of each photo that falls outside a square.
Storing the original and showing the square is the choice that keeps both the brand and the user's photo safe.

The larger shift is that Warang's format question is really a sharing question.
A private, offline-first keepsake app can still grow socially if each snap leaves the phone as a beautiful, privacy-safe object, and the Philippine habits of collecting stamps, sending pasalubong to the barkada and posting pag-uwi give Warang a local reason for every share.
The two unknowns to measure from day one of sharing are the share rate per saved snap and the share of new users who answer "a friend's snap" in onboarding, since no published study yet shows how much a branded frame is worth.
