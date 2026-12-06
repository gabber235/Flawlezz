# Changelog

## [0.3.1](https://github.com/gabber235/Flawlezz/compare/v0.3.0...v0.3.1) (2026-12-06)


### Bug fixes

* centre the settings gear and fixed size icon buttons ([d038418](https://github.com/gabber235/Flawlezz/commit/d0384184d5a4dff4272de6be74f00c23278a6d52))
* disable Next on final visual step and keep string option labels ([001f148](https://github.com/gabber235/Flawlezz/commit/001f1487dc5933daeb23948f69763456cc3c4d73))
* make tutor table grid lines legible on bubbles and cards ([03d7af6](https://github.com/gabber235/Flawlezz/commit/03d7af6009984904bf57fb3dfd0c870a77cb6c8e))
* prevent d.node entrance flash and raise focus dimming opacity ([32a34fa](https://github.com/gabber235/Flawlezz/commit/32a34fa8fe2a8e6df10f9fc1aeb7fec47a896ad5))
* smoothly animate the visual side panel on open and close ([4e01e0f](https://github.com/gabber235/Flawlezz/commit/4e01e0fdd9d11efd3cf9cc7c55644ae58a7017f4))

## [0.3.0](https://github.com/gabber235/Flawlezz/compare/v0.2.0...v0.3.0) (2026-12-04)


### Features

* voice fills the card from its sums, converts units, hears "I don't know", and keeps a journal ([#19](https://github.com/gabber235/Flawlezz/issues/19)) ([4df085b](https://github.com/gabber235/Flawlezz/commit/4df085b0e0f5417ead37f1c5b4e92550be8db7e5))


### Bug fixes

* a said "I don't know" stays on the card when the learner taps stop ([#22](https://github.com/gabber235/Flawlezz/issues/22)) ([1c22054](https://github.com/gabber235/Flawlezz/commit/1c220545cc1346e776599f00afebfeabd1ad07a4))
* a tutor visual's frame always gets its scene ([#23](https://github.com/gabber235/Flawlezz/issues/23)) ([aee86dc](https://github.com/gabber235/Flawlezz/commit/aee86dc010d253ad26df385f62b75cd75ca20f43))
* Claude Code no longer asks before every git push and curl ([#20](https://github.com/gabber235/Flawlezz/issues/20)) ([3e2928d](https://github.com/gabber235/Flawlezz/commit/3e2928dcbc03953d1d57d1c5e8e4db53ad03ffe2))
* the map measures its zoom buttons' corner in its own pixels ([#17](https://github.com/gabber235/Flawlezz/issues/17)) ([e9ea80a](https://github.com/gabber235/Flawlezz/commit/e9ea80ac2c0e7abc368c69f3ac3abf0c4ac0c048))
* the tutor's visuals draw in the installed app again ([#21](https://github.com/gabber235/Flawlezz/issues/21)) ([ca668ee](https://github.com/gabber235/Flawlezz/commit/ca668ee9c03a6244b999bf519610998746daf87b))

## [0.2.0](https://github.com/gabber235/Flawlezz/compare/v0.1.0...v0.2.0) (2026-12-02)


### Features

* **engine,screen,shell:** let voice fill the guess card and hear on the Neural Engine ([#4](https://github.com/gabber235/Flawlezz/issues/4)) ([1a1a01f](https://github.com/gabber235/Flawlezz/commit/1a1a01fe6684f558329335de9fe9bad7c0ecd3a7))
* **engine,screen:** let the tutor reshape the map when asked, drawn as cards and tiles ([#2](https://github.com/gabber235/Flawlezz/issues/2)) ([1b25ecc](https://github.com/gabber235/Flawlezz/commit/1b25eccf3a9933aaeda1336b155d68d18953164f))
* pictures of the screen, played against a scripted tutor ([99d11a4](https://github.com/gabber235/Flawlezz/commit/99d11a4de7f236923bdf40c5a19f54017f1cce20))
* prove changes with Fearlezz ([9117811](https://github.com/gabber235/Flawlezz/commit/9117811975ca4cafa54c492985cc51faad1e75cc))
* release the signed Mac app on GitHub releases ([5a747c9](https://github.com/gabber235/Flawlezz/commit/5a747c9a572ffd7888f0a9bb9032d29ab28e78b3))


### Bug fixes

* a long model name on the phone ends in an ellipsis instead of covering the title ([ab5c4ba](https://github.com/gabber235/Flawlezz/commit/ab5c4ba0f2ee584562ede5a1d6bb7539a28b5d40))
* **engine,protocol:** material reads unicode, UTF-16 and odd model replies right ([2172006](https://github.com/gabber235/Flawlezz/commit/21720063936a80eb09e8f3725d063d85fe4fc081))
* **engine:** saving, the event fan out and model fallback hold up under odd cases ([0127328](https://github.com/gabber235/Flawlezz/commit/0127328a94c69b12762ae801baf8d3f0c2239313))
* **engine:** tutor tools check file paths and blank text, and name the bad argument ([90182b3](https://github.com/gabber235/Flawlezz/commit/90182b3b550ee28bc029791a65e50e3f87d44caa))
* **sandbox:** an image pinned by its index digest pulls, and big manifests say why ([8b18891](https://github.com/gabber235/Flawlezz/commit/8b1889126890a22e0ba0314fa32425e91fc6a34f))
* **screen:** Enter while the engine is out of reach sends once it is back ([4f250ec](https://github.com/gabber235/Flawlezz/commit/4f250ec6082f6ab7144a660e38bf77f8e29f91cf))
* **screen:** table words stay whole, the chat stays at the bottom, one model is singular ([793d50f](https://github.com/gabber235/Flawlezz/commit/793d50fcf502867a657331fc76cd8b113f468ecf))
* **screen:** the map sits on whole device pixels ([33a106e](https://github.com/gabber235/Flawlezz/commit/33a106e2bdbb36c20b7ca468720350ff7c0c8c64))
* **screen:** the map's card to tile morph no longer leaves a dead animation behind ([e62c2e1](https://github.com/gabber235/Flawlezz/commit/e62c2e15bf40e366a3c3e072b13e97aff17ba9f8))
* **screen:** voice turns and pad zoom hold up when the learner acts fast ([1c704f0](https://github.com/gabber235/Flawlezz/commit/1c704f035f81524fcd6fe8ff75e4dd59821c9abf))
