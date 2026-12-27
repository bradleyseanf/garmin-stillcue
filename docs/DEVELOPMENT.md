# Development

Install [Garmin's SDK Manager](https://developer.garmin.com/connect-iq/sdk/) and download Connect IQ 9.3.1 with both [41 mm](https://developer.garmin.com/connect-iq/articles/device-reference/venu441mm.html) and [45 mm](https://developer.garmin.com/connect-iq/articles/device-reference/venu445mm.html) Venu 4 devices. Put the SDK's bin folder on PATH and use Java 17. Follow [Garmin's signing instructions](https://developer.garmin.com/connect-iq/connect-iq-basics/getting-started/) to create your own key outside the checkout. Keep it private and back it up.

```sh
export GARMIN_KEY="/path/outside/the/repository/developer_key.der"
scripts/build.sh release
connectiq
scripts/build.sh test
scripts/build.sh run 41
```

Keep the simulator open and idle when starting tests. Run `scripts/build.sh run 45` for the larger watch. The release command writes both watch binaries to `bin/`. Use `scripts/build.sh package` to prepare an IQ file for store submission.

GitHub Actions compiles both app sizes and the unit tests with minimal compile profiles built from the public specifications. Development artifacts use a new disposable signing key per run. Simulator tests run locally against Garmin's full profiles. Published release binaries use those official profiles and a private, offline signing key.

## Camera checks

The phone grants at most a full frame and six updates per request. Each update contains a full image or a JPEG atlas of changed 16 px blocks from a known full frame. If an update arrives without its reference, the watch requests a new image. A failed preview never repeats a shutter command.

Both devices must support region updates. A five-byte round trip checks whether the phone SDK can carry binary images before the watch asks for them. A failed probe falls back to Base64. JPEG tables live in both projects. Only the compressed scan and a bounded header cross the link.

After both sides agree on binary transfer, version 6 can carry two real exposures in one update. The earlier image is a complete scan. The latest is a full image or an update against the current reference. Only the latest can change that reference. A new packet or a camera action interrupts the 125 ms display timer. Both scans together fit in 2,784 bytes. For still scenes the phone can spend up to 2,304 bytes on one scan. If the link slows down, the phone returns to smaller transfers.

Test on both watch sizes. In addition to the unit tests, move a high-contrast subject from the left to right edge of the frame. Look for a single intact subject, including after dropped updates, lens changes and a pan. A successful transport callback alone cannot verify the display.

## Publish a signed build

Use Garmin’s official device profiles and your private key on your Mac. Set the new version in the manifest and keep the simulator open with no app running.

1. Run `python3 scripts/release.py prepare`. Review and commit `release/SHA256SUMS` with the changes. Push `dev` and wait for a passing build.
2. Run `python3 scripts/release.py stage /path/to/notes.md --before-main`. Both sizes run through the simulator tests. The signed programs are rebuilt and compared to the committed hashes. Only the PRGs and their checksums go to a GitHub draft.
3. Fast-forward `main` to that same commit. A successful owner push publishes the signed draft automatically after the build passes. Existing tags are left alone.

The release job checks the owner, both branch heads, build records, version, draft author, uploaders, expected filenames and every downloaded byte against the committed checksums. Pull requests have no publishing rights. Store packages and the signing key stay on the Mac. Keep a secure offline backup of the key.

If you promoted first, run the same stage command without `--before-main` after both branch builds pass. If a draft already exists, check it before retrying **Publish watch release** on `main` with the saved draft ID and checksum. The workflow never replaces an existing release.

## Ongoing checks

Dependabot groups GitHub Actions updates on Mondays. GitHub scans the workflow and Python tools with CodeQL. Garmin’s compiler checks Monkey C, which CodeQL does not analyze. Gitleaks scans the current tree and Git history. Automation uses short-lived job tokens. No publisher key is stored in GitHub.

## Artwork

The launcher and vector mark are original. Gabarito provides labels and Anybody supplies the display figures where used. The font sources come from [Google Fonts](https://github.com/google/fonts/tree/main/ofl) under the SIL Open Font License. See [licenses](../licenses). The two asset folders hold native-resolution glyph atlases and icons. The product images use captures from the Garmin simulator.
