# Media EQ — WM-Testing only

> [Continuidad de WM EQ Pulso](WM-EQ-PULSO.md) · versión de referencia, fallos de Spotify y pruebas pendientes. La descripción siguiente corresponde a la base.

The native keyboard's media header opens the quick panel. Start explicitly in
**Settings → Music apps → Media equalizer**; stop from either screen or its
ongoing notification. The EQ is off by default and does not start on boot.
Band changes persist locally; hiding the keyboard does not stop an active EQ.
Three quick ranges (bass, mids, treble), presets, and up to five extra cutoff
bands (40–16,000 Hz; −6 to +6 dB) share the same profile. Android's backend
provides cutoff bands rather than parametric Q filters.

The foreground service attaches only to positive, explicitly music-classified
effect sessions announced by compatible players. No global session 0, audio
recording, new network access, or privileged player tracking is used. A player
that does not announce a compatible session cannot be recovered. Attachment
means Android accepted the effect; it does not prove the sound route changed.

Build locally with Gradle:
```sh
./gradlew :app:assembleIntlDebug -Pwmkb.mediaEqSideBySide=true -Pwmkb.skipBenchmarks=true
```
The explicit flag gives just debug builds the ID
`com.wasimaster.wmkeyboard.eqtest`. Without the flag, the existing IDs and
signing remain unchanged. The QA build uses a debug signer only and does not
replace either regular WM or WM ES. No APK is uploaded by the public CI.

On a tester-authorized phone: confirm the existing keyboards remain installed;
choose the QA keyboard; enable EQ in Settings with audio stopped, start a
compatible player, and compare flat versus soft at low volume. Repeat by
speaker, wired, then AE01 Bluetooth; hide the keyboard and make sure playback
retains its adjustment. Check that disabling restores sound and that a
non-announcing player stays waiting rather than displaying a false active state.
Do not test against private recordings. Physical routing is not verified by CI.
