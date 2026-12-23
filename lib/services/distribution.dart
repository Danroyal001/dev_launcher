// Which copy of Dev Launcher this is. The GitHub copy updates itself from the
// releases page and can press Force stop for the person through its Recents
// accessibility service. The Google Play copy does neither: Play forbids an
// app updating itself outside Play, and allows the accessibility API only for
// accessibility tools. `tool/play_bundle.sh` builds the Play bundle with
// [builtFor] switched to `play`.

/// Where a copy of Dev Launcher is distributed.
enum LauncherDistribution { github, play }

/// The copy this build is. `tool/play_bundle.sh` rewrites this line for the
/// Google Play bundle and puts it back afterwards.
const LauncherDistribution builtFor = LauncherDistribution.github;

/// The copy the app behaves as: [builtFor], switched by tests.
LauncherDistribution distribution = builtFor;

/// Whether this copy checks GitHub for updates and offers downloads.
bool get selfUpdates => distribution == LauncherDistribution.github;

/// Whether this copy may press Force stop through the accessibility service.
bool get forceStopOffered => distribution == LauncherDistribution.github;
