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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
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

  String get language;

  String get systemDefault;

  String get followSystemLanguage;

  String get general;

  String get dataAndSync;

  String get misc;

  String get support;

  String get advanced;

  String get integrations;

  String get back;

  String get readerSettings;

  String get previousChapter;

  String get previousPage;

  String get nextPage;

  String get nextChapter;

  String get chaptersList;

  String get offline;

  String pageOf(int current, int total);

  String get searchHint;

  String get navigationStyle;

  String get quickPresets;

  String get options;

  String get islandAnchor;

  String get navigationModules;

  String get resetToDefault;

  String get shellShowLabels;

  String get shellShowLabelsSubtitle;

  String get shellShowDownload;

  String get shellShowDownloadSubtitle;

  String get shellBlurBackground;

  String get shellBlurBackgroundSubtitle;

  String get shellBarOpacity;

  String get shellEditModules;

  String get shellEditModulesSubtitle;

  String get shellModuleEditorHint;

  String get shellHaptics;

  String get shellHapticsSubtitle;

  String get shellResetDone;

  String get reorder;

  String get accountFallback;
  String get switchAccount;
  String couldNotObtainToken(String provider);
  String commentingAs(String provider);
  String episodeShort(String episode);
  String get noActiveSectionsOrSources;

  String get loadingSources;

  String get noDiscoverySourcesSelected;

  String get noSourcesAvailableYet;

  String get selectSources;

  String get welcomeBack;

  String get starOnGitHub;

  String get discoveryMode;

  String get airingCalendar;

  String get personalizeRecommendations;

  String get personalizeRecommendationsHint;

  String get noCategoriesAvailable;

  String get loadingGenreCategory;

  String get loadingExtensionSource;

  String get noActiveSourcesFound;

  String get enableExtensionSources;

  String get noDataFound;

  String get selectSourceOrExtension;

  String get cloudflareProtectionDetected;

  String get noBaseUrlToSolveCloudflare;

  String get solveCloudflareVerification;

  String get solveCloudflareVerifySource;

  String get fetching;

  String get retrySearch;

  String get switchSourceOrExtension;

  String get browseExtensions;

  String get noChaptersFound;

  String get noEpisodesFound;

  String get providerIndexingHint;

  String get retryFetching;

  String get batchDownload;

  String get sortedNewestFirst;

  String get sortedOldestFirst;

  String get episodeViewMode;

  String get sourceGeneric;

  String get thisWeek;

  String get closeSearch;

  String get searchAnime;

  String get searchAnimeRelease;

  String get debridHighBitrateReleases;

  String get refreshReleases;

  String get scrapingToshoAndNyaa;

  String get noTorrentReleasesFound;

  String get cachedZeroWait;

  String get dualAudio;

  String get openDetailsNoPlay;

  String get removeFromHistory;

  String get fixSource;

  String get removedFromHistory;

  String get sourcePreferenceUpdated;

  String get logOut;

  String get commentAccounts;

  String get connectMore;

  String get selectEpisodeDiscussion;

  String get filterLabel;

  String get allSeries;

  String get selectEpisode;

  String get couldNotLoadDiscussion;

  String get noCommentsYet;

  String get beFirstToShare;

  String get loadMore;

  String get signInToJoin;

  String get refreshComments;

  String get signIn;

  String get report;

  String get delete;

  String get reply;

  String get go;

  String failedToLoadFeed(String error);

  String failedToLoadSources(String error);

  String errorLoadingSources(String error);

  String noActiveSourcesOfType(String type);

  String failedToFetchEpisodes(String error);

  String sourceVerificationTitle(String source);

  String verificationCompletedRetrying(String source);

  String failedToLoadScheduleFrom(String source);

  String failedToLoadRelease(String error);

  String streamingRawRelease(String resolution);

  String uncompressedStreamsVia(String provider);

  String errorSearchingReleases(String error);

  String loginFailed(String error);

  String failedToPost(String error);

  String connectProvider(String provider);

  String logoutConfirmProvider(String provider);

  String enterEpisodeNumberRange(int max);

  String episodeDiscussion(String episode);

  String get githubStarDialogTitle;

  String get githubStarDialogBody;

  String get githubStarBannerTitle;

  String get githubStarBannerSubtitle;

  String get githubStarBannerBody;

  String get githubStarAction;

  String get githubStarAlreadyStarred;

  String get githubStarDiscord;

  String get githubStarDismiss;

  String get githubStarThanks;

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
