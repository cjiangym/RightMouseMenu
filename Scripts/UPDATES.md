# Sparkle updates

The production feed is served at the fixed HTTPS URL in `Config/Updates.xcconfig`. The `updates` branch contains the signed `appcast.xml`. The app uses Sparkle 2.10.1 and requires Ed25519 signatures on the feed and the full DMG before extraction. The appcast embeds plain-text release notes.

## Publish a release

1. Set `MARKETING_VERSION` and increment `CURRENT_PROJECT_VERSION` for both targets in `Scripts/generate_project.py` and `project.yml`. Regenerate the project, commit and push. Build the universal DMG with `bash Scripts/package_dmg.sh`.
2. Use the Sparkle tools from the [matching upstream release](https://github.com/sparkle-project/Sparkle/releases/tag/2.10.1). The production Keychain account is `rightmousemenu-release`. Keep a protected backup of this key. Existing installations trust the embedded public key, so preserve the key across releases. On a new release machine, import the existing key into its Keychain using Sparkle's `generate_keys`.
3. Upload the DMG with `gh release create` and publish the release. Include the ad hoc signing and lack of Apple notarization in the GitHub release notes.
4. Use a plain-text file for the notes shown inside the app. Publish the signed feed after the asset becomes publicly accessible:

   ```sh
   SPARKLE_TOOLS_DIR=/absolute/path/to/Sparkle/bin bash Scripts/publish_appcast.sh \
     v1.1.0 .build/release/RightMouseMenu-1.1.0-universal.dmg /path/to/update-notes.txt
   ```

The script downloads the public asset and compares SHA-256, checks the embedded update settings, signs the DMG and feed, then pushes the feed. It polls the exact URL used by the app and verifies the bytes and signature after the GitHub CDN refreshes. If feed publication or verification fails, rerun step 4 with the same DMG and notes. The same build can be retried with identical content. Use a higher build number if the package or notes change.

## Local update testing

Debug builds use the `com.stone.rightmousemenu.dev` identity and the local feed in `Config/Updates-Dev.xcconfig`. The test key uses the `rightmousemenu-dev` Keychain account. On another Mac, generate a local test key with `generate_keys --account rightmousemenu-dev` and pass its public key to each Debug build with the `RMM_UPDATE_KEY` build setting.

Build twice with different `CURRENT_PROJECT_VERSION` values and copy each app out of DerivedData before the next build. Create a DMG from each app with `hdiutil create -srcfolder <app-containing-directory> -format UDZO <archive.dmg>`. Install the older app from its DMG to a writable test directory. Put the newer DMG in a test web root and generate the local feed:

```sh
python3 Scripts/make_appcast.py <new-app>/Contents/Info.plist <web-root>/new.dmg \
  http://localhost:8765/new.dmg <notes.txt> <web-root>/appcast.xml \
  --tools /absolute/path/to/Sparkle/bin
python3 -m http.server 8765 --bind 127.0.0.1 --directory <web-root>
```

Open the older app and use **About → Check Now**. The server log records feed and archive requests. Check the installed build number after Sparkle relaunches it.
