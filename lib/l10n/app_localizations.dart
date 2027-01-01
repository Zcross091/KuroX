import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh')
  ];

  /// The name of the application
  ///
  /// In en, this message translates to:
  /// **'KuroX'**
  String get appName;

  /// Settings screen title
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @player.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get player;

  /// No description provided for @reader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get reader;

  /// No description provided for @extensions.
  ///
  /// In en, this message translates to:
  /// **'Extensions'**
  String get extensions;

  /// No description provided for @downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloads;

  /// No description provided for @tracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking'**
  String get tracking;

  /// No description provided for @library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get library;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @backup.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get backup;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @debug.
  ///
  /// In en, this message translates to:
  /// **'Debug'**
  String get debug;

  /// No description provided for @logs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// No description provided for @updates.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updates;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security & Privacy'**
  String get security;

  /// No description provided for @discordRpc.
  ///
  /// In en, this message translates to:
  /// **'Discord RPC'**
  String get discordRpc;

  /// No description provided for @troubleshoot.
  ///
  /// In en, this message translates to:
  /// **'Troubleshoot & Repair'**
  String get troubleshoot;

  /// No description provided for @cache.
  ///
  /// In en, this message translates to:
  /// **'Cache Manager'**
  String get cache;

  /// No description provided for @content.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get content;

  /// No description provided for @permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissions;

  /// No description provided for @ui.
  ///
  /// In en, this message translates to:
  /// **'UI'**
  String get ui;

  /// No description provided for @addons.
  ///
  /// In en, this message translates to:
  /// **'Addons'**
  String get addons;

  /// No description provided for @gestureCustomization.
  ///
  /// In en, this message translates to:
  /// **'Gesture Customization'**
  String get gestureCustomization;

  /// No description provided for @shellCustomizer.
  ///
  /// In en, this message translates to:
  /// **'Shell Customizer'**
  String get shellCustomizer;

  /// No description provided for @subtitleDebug.
  ///
  /// In en, this message translates to:
  /// **'Subtitle Debug'**
  String get subtitleDebug;

  /// No description provided for @extensionFrameworkDebug.
  ///
  /// In en, this message translates to:
  /// **'Extension Framework Debug'**
  String get extensionFrameworkDebug;

  /// No description provided for @trackerBioDebug.
  ///
  /// In en, this message translates to:
  /// **'Tracker Bio Debug'**
  String get trackerBioDebug;

  /// No description provided for @anime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get anime;

  /// No description provided for @manga.
  ///
  /// In en, this message translates to:
  /// **'Manga'**
  String get manga;

  /// No description provided for @novel.
  ///
  /// In en, this message translates to:
  /// **'Novel'**
  String get novel;

  /// No description provided for @episode.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get episode;

  /// No description provided for @chapter.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get chapter;

  /// No description provided for @watching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get watching;

  /// No description provided for @reading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get reading;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @planToWatch.
  ///
  /// In en, this message translates to:
  /// **'Plan to Watch'**
  String get planToWatch;

  /// No description provided for @planToRead.
  ///
  /// In en, this message translates to:
  /// **'Plan to Read'**
  String get planToRead;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'On Hold'**
  String get paused;

  /// No description provided for @dropped.
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get dropped;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get noResults;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for Updates'**
  String get checkForUpdates;

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re up to date!'**
  String get upToDate;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update Available'**
  String get updateAvailable;

  /// No description provided for @downloadUpdate.
  ///
  /// In en, this message translates to:
  /// **'Download Update'**
  String get downloadUpdate;

  /// No description provided for @profileNotLinked.
  ///
  /// In en, this message translates to:
  /// **'Not linked'**
  String get profileNotLinked;

  /// No description provided for @linkAccount.
  ///
  /// In en, this message translates to:
  /// **'Link Account'**
  String get linkAccount;

  /// No description provided for @unlinkAccount.
  ///
  /// In en, this message translates to:
  /// **'Unlink Account'**
  String get unlinkAccount;

  /// No description provided for @syncProgress.
  ///
  /// In en, this message translates to:
  /// **'Sync Progress'**
  String get syncProgress;

  /// No description provided for @lastSynced.
  ///
  /// In en, this message translates to:
  /// **'Last synced'**
  String get lastSynced;

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get neverSynced;

  /// No description provided for @shellStyle.
  ///
  /// In en, this message translates to:
  /// **'Shell Style'**
  String get shellStyle;

  /// No description provided for @shellCustomizerDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize the navigation shell appearance and layout'**
  String get shellCustomizerDescription;

  /// No description provided for @presetGallery.
  ///
  /// In en, this message translates to:
  /// **'Preset Gallery'**
  String get presetGallery;

  /// No description provided for @moduleEditor.
  ///
  /// In en, this message translates to:
  /// **'Module Editor'**
  String get moduleEditor;

  /// No description provided for @savePreset.
  ///
  /// In en, this message translates to:
  /// **'Save Preset'**
  String get savePreset;

  /// No description provided for @loadPreset.
  ///
  /// In en, this message translates to:
  /// **'Load Preset'**
  String get loadPreset;

  /// No description provided for @deletePreset.
  ///
  /// In en, this message translates to:
  /// **'Delete Preset'**
  String get deletePreset;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @systemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemDefault;

  /// No description provided for @followSystemLanguage.
  ///
  /// In en, this message translates to:
  /// **'Follow your device language'**
  String get followSystemLanguage;

  /// No description provided for @general.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get general;

  /// No description provided for @dataAndSync.
  ///
  /// In en, this message translates to:
  /// **'Data & Sync'**
  String get dataAndSync;

  /// No description provided for @misc.
  ///
  /// In en, this message translates to:
  /// **'Miscellaneous'**
  String get misc;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// No description provided for @integrations.
  ///
  /// In en, this message translates to:
  /// **'Integrations'**
  String get integrations;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @readerSettings.
  ///
  /// In en, this message translates to:
  /// **'Reader Settings'**
  String get readerSettings;

  /// No description provided for @previousChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get previousChapter;

  /// No description provided for @previousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPage;

  /// No description provided for @nextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPage;

  /// No description provided for @nextChapter.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get nextChapter;

  /// No description provided for @chaptersList.
  ///
  /// In en, this message translates to:
  /// **'Chapters list'**
  String get chaptersList;

  /// No description provided for @offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offline;

  /// Page indicator accessibility label
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String pageOf(int current, int total);

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search anime or manga...'**
  String get searchHint;

  /// No description provided for @navigationStyle.
  ///
  /// In en, this message translates to:
  /// **'Navigation Style'**
  String get navigationStyle;

  /// No description provided for @quickPresets.
  ///
  /// In en, this message translates to:
  /// **'Quick Presets'**
  String get quickPresets;

  /// No description provided for @options.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get options;

  /// No description provided for @islandAnchor.
  ///
  /// In en, this message translates to:
  /// **'Island Anchor'**
  String get islandAnchor;

  /// No description provided for @navigationModules.
  ///
  /// In en, this message translates to:
  /// **'Navigation Modules'**
  String get navigationModules;

  /// No description provided for @resetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to Default'**
  String get resetToDefault;

  /// No description provided for @shellShowLabels.
  ///
  /// In en, this message translates to:
  /// **'Show Labels'**
  String get shellShowLabels;

  /// No description provided for @shellShowLabelsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display text labels next to icons'**
  String get shellShowLabelsSubtitle;

  /// No description provided for @shellShowDownload.
  ///
  /// In en, this message translates to:
  /// **'Show Download Button'**
  String get shellShowDownload;

  /// No description provided for @shellShowDownloadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Quick access to active downloads'**
  String get shellShowDownloadSubtitle;

  /// No description provided for @shellBlurBackground.
  ///
  /// In en, this message translates to:
  /// **'Blur Background'**
  String get shellBlurBackground;

  /// No description provided for @shellBlurBackgroundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Apply backdrop blur to the navigation bar'**
  String get shellBlurBackgroundSubtitle;

  /// No description provided for @shellBarOpacity.
  ///
  /// In en, this message translates to:
  /// **'Bar Opacity'**
  String get shellBarOpacity;

  /// No description provided for @shellEditModules.
  ///
  /// In en, this message translates to:
  /// **'Edit Modules'**
  String get shellEditModules;

  /// No description provided for @shellEditModulesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reorder or hide navigation tabs'**
  String get shellEditModulesSubtitle;

  /// No description provided for @shellModuleEditorHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. Toggle visibility with the switch.'**
  String get shellModuleEditorHint;

  /// No description provided for @shellHaptics.
  ///
  /// In en, this message translates to:
  /// **'Haptic Feedback'**
  String get shellHaptics;

  /// No description provided for @shellHapticsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Vibrate when interacting with navigation'**
  String get shellHapticsSubtitle;

  /// No description provided for @shellResetDone.
  ///
  /// In en, this message translates to:
  /// **'Shell reset to default'**
  String get shellResetDone;

  /// No description provided for @reorder.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get reorder;

  /// No description provided for @noActiveSectionsOrSources.
  ///
  /// In en, this message translates to:
  /// **'No active sections or sources'**
  String get noActiveSectionsOrSources;

  /// No description provided for @loadingSources.
  ///
  /// In en, this message translates to:
  /// **'Loading sources...'**
  String get loadingSources;

  /// No description provided for @noDiscoverySourcesSelected.
  ///
  /// In en, this message translates to:
  /// **'No discovery sources selected.'**
  String get noDiscoverySourcesSelected;

  /// No description provided for @noSourcesAvailableYet.
  ///
  /// In en, this message translates to:
  /// **'No sources available for your selection yet.'**
  String get noSourcesAvailableYet;

  /// No description provided for @selectSources.
  ///
  /// In en, this message translates to:
  /// **'Select Sources'**
  String get selectSources;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @starOnGitHub.
  ///
  /// In en, this message translates to:
  /// **'Star KuroX on GitHub'**
  String get starOnGitHub;

  /// No description provided for @discoveryMode.
  ///
  /// In en, this message translates to:
  /// **'Discovery Mode'**
  String get discoveryMode;

  /// No description provided for @airingCalendar.
  ///
  /// In en, this message translates to:
  /// **'Airing Calendar'**
  String get airingCalendar;

  /// No description provided for @personalizeRecommendations.
  ///
  /// In en, this message translates to:
  /// **'Personalize Your Recommendations'**
  String get personalizeRecommendations;

  /// No description provided for @personalizeRecommendationsHint.
  ///
  /// In en, this message translates to:
  /// **'Tap ❤️ or set status to \"Completed\" on any anime to train your recommendations.'**
  String get personalizeRecommendationsHint;

  /// No description provided for @noCategoriesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No categories available'**
  String get noCategoriesAvailable;

  /// No description provided for @loadingGenreCategory.
  ///
  /// In en, this message translates to:
  /// **'Loading Genre Category'**
  String get loadingGenreCategory;

  /// No description provided for @loadingExtensionSource.
  ///
  /// In en, this message translates to:
  /// **'Loading Extension Source'**
  String get loadingExtensionSource;

  /// No description provided for @noActiveSourcesFound.
  ///
  /// In en, this message translates to:
  /// **'No active sources found. Enable extensions in settings.'**
  String get noActiveSourcesFound;

  /// No description provided for @enableExtensionSources.
  ///
  /// In en, this message translates to:
  /// **'Enable extension sources in Discovery settings.'**
  String get enableExtensionSources;

  /// No description provided for @noDataFound.
  ///
  /// In en, this message translates to:
  /// **'No data found'**
  String get noDataFound;

  /// No description provided for @selectSourceOrExtension.
  ///
  /// In en, this message translates to:
  /// **'Select Source / Extension'**
  String get selectSourceOrExtension;

  /// No description provided for @cloudflareProtectionDetected.
  ///
  /// In en, this message translates to:
  /// **'Cloudflare protection detected for this source. Solve the verification challenge to load content.'**
  String get cloudflareProtectionDetected;

  /// No description provided for @noBaseUrlToSolveCloudflare.
  ///
  /// In en, this message translates to:
  /// **'No base URL found to solve Cloudflare.'**
  String get noBaseUrlToSolveCloudflare;

  /// No description provided for @solveCloudflareVerification.
  ///
  /// In en, this message translates to:
  /// **'Solve Cloudflare Verification'**
  String get solveCloudflareVerification;

  /// No description provided for @solveCloudflareVerifySource.
  ///
  /// In en, this message translates to:
  /// **'Solve Cloudflare / Verify Source'**
  String get solveCloudflareVerifySource;

  /// No description provided for @fetching.
  ///
  /// In en, this message translates to:
  /// **'Fetching...'**
  String get fetching;

  /// No description provided for @retrySearch.
  ///
  /// In en, this message translates to:
  /// **'Retry Search'**
  String get retrySearch;

  /// No description provided for @switchSourceOrExtension.
  ///
  /// In en, this message translates to:
  /// **'Switch Source / Extension'**
  String get switchSourceOrExtension;

  /// No description provided for @browseExtensions.
  ///
  /// In en, this message translates to:
  /// **'Browse Extensions'**
  String get browseExtensions;

  /// No description provided for @noChaptersFound.
  ///
  /// In en, this message translates to:
  /// **'No chapters found for this source.'**
  String get noChaptersFound;

  /// No description provided for @noEpisodesFound.
  ///
  /// In en, this message translates to:
  /// **'No episodes found for this source.'**
  String get noEpisodesFound;

  /// No description provided for @providerIndexingHint.
  ///
  /// In en, this message translates to:
  /// **'The provider may still be indexing, or the match might need to be retried.'**
  String get providerIndexingHint;

  /// No description provided for @retryFetching.
  ///
  /// In en, this message translates to:
  /// **'Retry Fetching'**
  String get retryFetching;

  /// No description provided for @batchDownload.
  ///
  /// In en, this message translates to:
  /// **'Batch Download'**
  String get batchDownload;

  /// No description provided for @sortedNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'Sorted Newest First'**
  String get sortedNewestFirst;

  /// No description provided for @sortedOldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Sorted Oldest First'**
  String get sortedOldestFirst;

  /// No description provided for @episodeViewMode.
  ///
  /// In en, this message translates to:
  /// **'Episode View Mode'**
  String get episodeViewMode;

  /// No description provided for @sourceGeneric.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceGeneric;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get thisWeek;

  /// No description provided for @closeSearch.
  ///
  /// In en, this message translates to:
  /// **'Close Search'**
  String get closeSearch;

  /// No description provided for @searchAnime.
  ///
  /// In en, this message translates to:
  /// **'Search Anime'**
  String get searchAnime;

  /// No description provided for @searchAnimeRelease.
  ///
  /// In en, this message translates to:
  /// **'Search anime release...'**
  String get searchAnimeRelease;

  /// No description provided for @debridHighBitrateReleases.
  ///
  /// In en, this message translates to:
  /// **'Debrid High-Bitrate Releases'**
  String get debridHighBitrateReleases;

  /// No description provided for @refreshReleases.
  ///
  /// In en, this message translates to:
  /// **'Refresh releases'**
  String get refreshReleases;

  /// No description provided for @scrapingToshoAndNyaa.
  ///
  /// In en, this message translates to:
  /// **'Scraping AnimeTosho & Nyaa...'**
  String get scrapingToshoAndNyaa;

  /// No description provided for @noTorrentReleasesFound.
  ///
  /// In en, this message translates to:
  /// **'No torrent releases found for this episode.'**
  String get noTorrentReleasesFound;

  /// No description provided for @cachedZeroWait.
  ///
  /// In en, this message translates to:
  /// **'Cached (0ms wait)'**
  String get cachedZeroWait;

  /// No description provided for @dualAudio.
  ///
  /// In en, this message translates to:
  /// **'Dual Audio'**
  String get dualAudio;

  /// No description provided for @openDetailsNoPlay.
  ///
  /// In en, this message translates to:
  /// **'Open Details (No Play)'**
  String get openDetailsNoPlay;

  /// No description provided for @removeFromHistory.
  ///
  /// In en, this message translates to:
  /// **'Remove from History'**
  String get removeFromHistory;

  /// No description provided for @fixSource.
  ///
  /// In en, this message translates to:
  /// **'Fix Source'**
  String get fixSource;

  /// No description provided for @removedFromHistory.
  ///
  /// In en, this message translates to:
  /// **'Removed from history'**
  String get removedFromHistory;

  /// No description provided for @sourcePreferenceUpdated.
  ///
  /// In en, this message translates to:
  /// **'Source preference updated! Try playing again.'**
  String get sourcePreferenceUpdated;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logOut;

  /// No description provided for @commentAccounts.
  ///
  /// In en, this message translates to:
  /// **'Comment Accounts'**
  String get commentAccounts;

  /// No description provided for @connectMore.
  ///
  /// In en, this message translates to:
  /// **'CONNECT MORE'**
  String get connectMore;

  /// No description provided for @selectEpisodeDiscussion.
  ///
  /// In en, this message translates to:
  /// **'Select Episode Discussion'**
  String get selectEpisodeDiscussion;

  /// No description provided for @filterLabel.
  ///
  /// In en, this message translates to:
  /// **'Filter:'**
  String get filterLabel;

  /// No description provided for @allSeries.
  ///
  /// In en, this message translates to:
  /// **'All Series'**
  String get allSeries;

  /// No description provided for @selectEpisode.
  ///
  /// In en, this message translates to:
  /// **'Select Episode'**
  String get selectEpisode;

  /// No description provided for @couldNotLoadDiscussion.
  ///
  /// In en, this message translates to:
  /// **'Could not load discussion'**
  String get couldNotLoadDiscussion;

  /// No description provided for @noCommentsYet.
  ///
  /// In en, this message translates to:
  /// **'No comments yet'**
  String get noCommentsYet;

  /// No description provided for @beFirstToShare.
  ///
  /// In en, this message translates to:
  /// **'Be the first to share your thoughts.'**
  String get beFirstToShare;

  /// No description provided for @loadMore.
  ///
  /// In en, this message translates to:
  /// **'Load More'**
  String get loadMore;

  /// No description provided for @signInToJoin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to join the discussion'**
  String get signInToJoin;

  /// No description provided for @refreshComments.
  ///
  /// In en, this message translates to:
  /// **'Refresh Comments'**
  String get refreshComments;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @report.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get report;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @go.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get go;

  /// No description provided for @failedToLoadFeed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load feed: {error}'**
  String failedToLoadFeed(String error);

  /// No description provided for @failedToLoadSources.
  ///
  /// In en, this message translates to:
  /// **'Failed to load sources: {error}'**
  String failedToLoadSources(String error);

  /// No description provided for @errorLoadingSources.
  ///
  /// In en, this message translates to:
  /// **'Error loading sources: {error}'**
  String errorLoadingSources(String error);

  /// No description provided for @noActiveSourcesOfType.
  ///
  /// In en, this message translates to:
  /// **'No active {type} sources'**
  String noActiveSourcesOfType(String type);

  /// No description provided for @failedToFetchEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Failed to fetch episodes: {error}'**
  String failedToFetchEpisodes(String error);

  /// No description provided for @sourceVerificationTitle.
  ///
  /// In en, this message translates to:
  /// **'{source} Verification'**
  String sourceVerificationTitle(String source);

  /// No description provided for @verificationCompletedRetrying.
  ///
  /// In en, this message translates to:
  /// **'Verification completed for {source}! Retrying...'**
  String verificationCompletedRetrying(String source);

  /// No description provided for @failedToLoadScheduleFrom.
  ///
  /// In en, this message translates to:
  /// **'Failed to load schedule from {source}'**
  String failedToLoadScheduleFrom(String source);

  /// No description provided for @failedToLoadRelease.
  ///
  /// In en, this message translates to:
  /// **'Failed to load release: {error}'**
  String failedToLoadRelease(String error);

  /// No description provided for @streamingRawRelease.
  ///
  /// In en, this message translates to:
  /// **'Streaming raw {resolution} release via Debrid'**
  String streamingRawRelease(String resolution);

  /// No description provided for @uncompressedStreamsVia.
  ///
  /// In en, this message translates to:
  /// **'Uncompressed BDMV & 10-bit HEVC streams via {provider}'**
  String uncompressedStreamsVia(String provider);

  /// No description provided for @errorSearchingReleases.
  ///
  /// In en, this message translates to:
  /// **'Error searching releases: {error}'**
  String errorSearchingReleases(String error);

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed: {error}'**
  String loginFailed(String error);

  /// No description provided for @failedToPost.
  ///
  /// In en, this message translates to:
  /// **'Failed to post: {error}'**
  String failedToPost(String error);

  /// No description provided for @connectProvider.
  ///
  /// In en, this message translates to:
  /// **'Connect {provider}'**
  String connectProvider(String provider);

  /// No description provided for @logoutConfirmProvider.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to log out of {provider}?'**
  String logoutConfirmProvider(String provider);

  /// No description provided for @enterEpisodeNumberRange.
  ///
  /// In en, this message translates to:
  /// **'Enter episode number (1 - {max})...'**
  String enterEpisodeNumberRange(int max);

  /// No description provided for @episodeDiscussion.
  ///
  /// In en, this message translates to:
  /// **'Episode {episode} Discussion'**
  String episodeDiscussion(String episode);

  /// No description provided for @accountFallback.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountFallback;

  /// No description provided for @switchAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchAccount;

  /// No description provided for @couldNotObtainToken.
  ///
  /// In en, this message translates to:
  /// **'Could not obtain access token for {provider}.'**
  String couldNotObtainToken(String provider);

  /// No description provided for @commentingAs.
  ///
  /// In en, this message translates to:
  /// **'Commenting as {provider}'**
  String commentingAs(String provider);

  /// No description provided for @episodeShort.
  ///
  /// In en, this message translates to:
  /// **'Ep {episode}'**
  String episodeShort(String episode);

  /// No description provided for @githubStarDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoying KuroX?'**
  String get githubStarDialogTitle;

  /// No description provided for @githubStarDialogBody.
  ///
  /// In en, this message translates to:
  /// **'KuroX is free, ad-free and open source. A star on GitHub takes only 5 seconds and helps other anime fans discover the app — it is the single biggest visibility boost for an independent project.\n\nThank you for supporting KuroX! ❤️'**
  String get githubStarDialogBody;

  /// No description provided for @githubStarBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoying KuroX? Star it on GitHub!'**
  String get githubStarBannerTitle;

  /// No description provided for @githubStarBannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Free and open source — a star takes 5 seconds'**
  String get githubStarBannerSubtitle;

  /// No description provided for @githubStarBannerBody.
  ///
  /// In en, this message translates to:
  /// **'A star helps other anime fans discover KuroX and keeps development motivated. Already starred or just want to hang out? Join the Discord! ❤️'**
  String get githubStarBannerBody;

  /// No description provided for @githubStarAction.
  ///
  /// In en, this message translates to:
  /// **'Star on GitHub'**
  String get githubStarAction;

  /// No description provided for @githubStarAlreadyStarred.
  ///
  /// In en, this message translates to:
  /// **'Already starred'**
  String get githubStarAlreadyStarred;

  /// No description provided for @githubStarDiscord.
  ///
  /// In en, this message translates to:
  /// **'Discord'**
  String get githubStarDiscord;

  /// No description provided for @githubStarDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get githubStarDismiss;

  /// No description provided for @githubStarThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you so much for your support! ❤️'**
  String get githubStarThanks;

  /// No description provided for @githubStarLaunchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open GitHub. Please try again.'**
  String get githubStarLaunchFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
