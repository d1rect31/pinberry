import 'dart:ui' as ui;

// Abstract contract for all Pinberry localized string bundles.
enum AppLanguage {
  en('en', 'English'),
  ru('ru', 'Русский'),
  zh('zh', '中文');

  final String code;
  final String displayName;
  const AppLanguage(this.code, this.displayName);

  static AppLanguage fromCode(String code) {
    return AppLanguage.values.firstWhere(
      (l) => l.code == code,
      orElse: () => AppLanguage.en,
    );
  }

  /// Pulls the user's device/system language, matching against supported [AppLanguage],
  /// otherwise defaults to English.
  static AppLanguage resolveDeviceLanguage([List<ui.Locale>? locales]) {
    try {
      final preferredLocales =
          locales ?? ui.PlatformDispatcher.instance.locales;
      for (final locale in preferredLocales) {
        final code = locale.languageCode.toLowerCase();
        for (final lang in AppLanguage.values) {
          if (lang.code == code) {
            return lang;
          }
        }
      }
    } catch (_) {}
    return AppLanguage.en;
  }
}

abstract class AppStringsBase {
  // App Branding
  String get appName;
  String get privateMediaLibrary;

  // Common Actions & Labels
  String get cancel;
  String get save;
  String get delete;
  String get remove;
  String get create;
  String get add;
  String get retry;
  String get tryAgain;
  String get search;
  String get reset;
  String get select;
  String get selectAll;
  String get deselectAll;
  String get anonymous;
  String get anonymousUser;
  String get userDefault;
  String get newAction;
  String get post;

  // Auth / Login
  String get welcomeToApp;
  String get signInToAccessFeed;
  String get usernameOrEmail;
  String get usernameOrEmailRequired;
  String get password;
  String get signIn;
  String get passwordRequired;

  // Feed Screen
  String get searchPinsHint;
  String get noPinsYet;
  String get beTheFirstToUpload;
  String get noMatchingMedia;
  String get adjustFiltersToSeeMore;
  String get couldNotLoadFeed;
  String get resetFilters;
  String get uploadPin;
  String get noLikedPins;
  String get likedPinsFeedHint;
  String get filterFeedTooltip;

  // Filter Sheet
  String get filter;
  String get newestFirst;
  String get oldestFirst;
  String get photos;
  String get videos;
  String get albums;
  String get liked;
  String get showHidden;
  String get applyFilters;

  // Pin Detail Screen
  String get saveToGallery;
  String get saveVideoToGallery;
  String get saving;
  String get tapToZoom;
  String get moreLikeThis;
  String get backToFeed;
  String get pinDeletedSuccess;
  String get pinDeleteFailed;
  String get galleryPermissionRequired;
  String get videoSavedSuccess;
  String get photoSavedSuccess;
  String get deletePinConfirmTitle;
  String get deletePinConfirmMessage;
  String get shareLinkCopiedWeb;
  String get likePinTooltip;
  String get unlikePinTooltip;
  String get saveToCollectionTooltip;
  String get sharePinTooltip;
  String get shareAlbumTooltip;
  String get editPinTooltip;
  String get deletePinTooltip;
  String get shareLinkCopied;
  String get preparingVideoToShare;
  String get preparingImageToShare;
  String get loadingFullResolution;
  String get failedToLoadFullImage;
  String get tapToRetry;

  // Video Player & Offline Cache
  String get noVideoSourceFound;
  String get downloadFailedCheckConnection;
  String get slowCellularConnection;
  String get downloadAndPlayDisk;
  String get retryStream;
  String get savingToLocalDiskOffline;
  String get cachedOffline;
  String get loadingVideo;

  // Comments
  String get comments;
  String get noCommentsYet;
  String get addCommentHint;
  String get deleteCommentConfirmTitle;
  String get deleteCommentConfirmMessage;

  // Albums & Favourites
  String get favourites;
  String get collections;
  String get collectionsAlbums;
  String get likes;
  String get newAlbum;
  String get editAlbum;
  String get deleteAlbum;
  String get noAlbumsPromptEdit;
  String get noLikedPinsYet;
  String get likePinsPrompt;
  String get noCollectionsYet;
  String get createCollectionPrompt;
  String get createAlbumsPrompt;
  String get noPinsInAlbumYet;
  String get albumTitleHint;
  String get albumDescriptionHint;
  String get albumTitleRequired;
  String get removeFromAlbum;
  String get removeSelectedFromAlbumTooltip;
  String get addPins;
  String get editAlbumTooltip;
  String get deleteAlbumTooltip;
  String get failedToAddPinsToAlbum;
  String get failedToRemovePinsFromAlbum;

  // Album Pin Selection (AddPhotosScreen / AddPhotosToAlbumSheet)
  String get selectPins;
  String get noPins;
  String get noLikedPinsShort;
  String get noMatchingPins;
  String get allPinsInAlbum;
  String get albumLimitReached;
  String get adding;

  // Save to Album Sheet
  String get saveToCollection;

  // Edit Pin Sheet
  String get editPinTitle;
  String get pinTitleLabel;
  String get pinTitleHint;
  String get pinDescriptionLabel;
  String get pinDescriptionHint;
  String get pinTagsLabel;
  String get pinTagsHint;
  String get pinUpdated;
  String get pinUpdateFailed;
  String get enterTitleForPin;

  // Hidden Pins & Albums
  String get hidePin;
  String get unhidePin;
  String get pinHiddenBadge;
  String get pinHiddenSuccess;
  String get pinUnhiddenSuccess;
  String get hideFromFeedPrompt;
  String get hideFromFeedDesc;
  String get hideAlbumPrompt;
  String get hideAlbumDesc;
  String get myCollections;
  String get otherCollections;

  // Upload Screen
  String get createPin;
  String get createVideoPin;
  String get uploadVideoPin;
  String get selectMedia;
  String get photoFromGallery;
  String get takePhoto;
  String get videoFromGallery;
  String get recordVideo;
  String get chooseMedia;
  String get mediaFormatHint;
  String get generatingTags;
  String get copyFromLatestPin;
  String get noPreviousTagsFound;
  String get uploadingMedia;
  String get uploadPinButton;
  String get selectMediaPrompt;
  String get videoNotReady;
  String get enterTitlePrompt;
  String get pinUploadedSuccess;
  String get videoUploadedSuccess;
  String get uploadFailed;
  String get videoFileTooLarge;
  String get compressingVideo;
  String get optimizingVideoSize;
  String get addCatchyTitle;
  String get descriptionOptional;
  String get whatIsPinAboutNotes;

  // Profile & Appearance
  String get profileAndSettings;
  String get displayName;
  String get username;
  String get themeSettings;
  String get mode;
  String get themeSystem;
  String get themeDark;
  String get themeLight;
  String get customPalette;
  String get enableGradient;
  String get patternBackground;
  String get pins;
  String get languageAndText;
  String get language;
  String get selectLanguage;
  String get autoTagging;
  String get showLikeCounts;
  String get experimental;
  String get colorPalettes;
  String get editColors;
  String get security;
  String get changePassword;
  String get oldPassword;
  String get newPassword;
  String get confirmNewPassword;
  String get passwordChangedSuccess;
  String get passwordsDoNotMatch;
  String get passwordTooShort;
  String get currentPasswordRequired;
  String get applyPalette;
  String get preview;
  String get startColorTopLeft;
  String get endColorBottomRight;
  String get signOut;
  String get signOutConfirmMessage;
  String get saveProfileDetails;
  String get profileSaved;
  String get profilePictureUpdated;
  String get failedToUpdateProfile;

  // Server Configuration & Details
  String get advanced;
  String get serverConfiguration;
  String get serverUrl;
  String get serverUrlHint;
  String get localLanUrlOptional;
  String get localLanUrlHint;
  String get localLanUrlHelper;
  String get invalidServerUrl;
  String get testConnection;
  String get testingConnection;
  String get connectedStatus;
  String get unreachableStatus;
  String get serverNotConfigured;
  String get serverSaved;
  String get serverDetails;
  String get serviceProvider;
  String get webLink;
  String get activeConnection;
  String get ipAddress;
  String get status;
  String get capabilities;
  String get webSharePreviews;
  String get edgeVideoCache;
  String get aiAutoTagging;
  String get available;
  String get unavailable;
  String get requiresCloudflareWorker;
  String get changeServer;
  String get changeServerConfirmTitle;
  String get changeServerConfirmMessage;
  String get directLan;
  String get remoteHttps;
  String get notConfigured;
  String get copiedToClipboard;
  String get albumShareRequiresWorker;
  String get failedToShareFile;
  String get addMedia;
  String get openGallery;
  String get camera;
  String get video;
  String get crop;
  String get regenerateTags;
  String get copyRecent;
  String get photoFileTooLarge;
  String get discardDraftTitle;
  String get discardDraftMessage;
  String get discard;

  // Dynamic Formatter Functions
  String createPinsCount(int count);
  String postCount(int count);
  String uploadPinsCount(int count);
  String uploadingProgress(int current, int total);
  String pinsUploadedSuccess(int count);
  String photoMissingTitle(int index);
  String batchLimitReached(int max);
  String partialUploadSummary(int uploaded, int total, int failedIndex);
  String discardDraftCountTitle(int count);
  String pinsCount(int count);
  String addPinsCount(int count);
  String addCount(int count);
  String selectedPinsCount(int count);
  String uploadedAt(String date);
  String commentsCount(int count);
  String searchChipLabel(String query);
  String removePinsFromAlbumConfirm(int count, String albumTitle);
  String deleteAlbumConfirmNamed(String albumTitle);
  String copiedTagsFromLatestPin(int count);
  String compressionPercentCompleted(int percent);
  String videoDurationLimitExceeded(String durationSec);
  String saveFailedWithReason(String reason);
  String pickPhotoFailed(String error);
  String processVideoFailed(String error);
  String pickAvatarFailed(String error);
  String errorPlayingVideo(String error);
  String downloadingVideoPercent(int percent);
  String cachingToDiskPercent(int percent);
  String bufferingPercent(int percent);
  String loadingVideoSeconds(int seconds);
}
