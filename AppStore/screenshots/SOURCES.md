# Photos used in the App Store screenshots

All are works of the U.S. National Park Service, public domain (Public Domain
Mark on Wikimedia Commons, no attribution required). Downloaded 30 Dec 2026.
The "edited" versions are colour grades made for these screenshots.

| Photo | Source |
| --- | --- |
| Lake McDonald, Shores Edge B (NPS / Tim Rains) | https://commons.wikimedia.org/wiki/File:Lake_McDonald-_Shores_Edge_B_(30284304840).jpg |
| Beargrass Path (NPS / Tim Rains) | https://commons.wikimedia.org/wiki/File:Beargrass_Path_(20725470908).jpg |

`captures/` holds the raw simulator screenshots; `spec.json` sets the headlines.
Rebuild the finished images with:

```bash
swift Tools/make-screenshots.swift AppStore/screenshots/spec.json AppStore/screenshots
```
