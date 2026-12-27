import 'app_strings_base.dart';
import 'app_strings_en.dart';
import 'app_strings_ru.dart';
import 'app_strings_zh.dart';

export 'app_strings_base.dart';
export 'app_strings_en.dart';
export 'app_strings_ru.dart';
export 'app_strings_zh.dart';

/// Centralized access point for all user-facing strings across Pinberry.
/// Delegates dynamically to active [AppStringsBase] language bundle.
class AppStrings {
  AppStrings._();

  static const AppStringsEn _en = AppStringsEn();
  static const AppStringsRu _ru = AppStringsRu();
  static const AppStringsZh _zh = AppStringsZh();

  static AppLanguage _currentLanguage = AppLanguage.resolveDeviceLanguage();
  static AppLanguage get currentLanguage => _currentLanguage;

  static AppStringsBase _current = _bundleForLanguage(_currentLanguage);
  static AppStringsBase get current => _current;

  static AppStringsBase _bundleForLanguage(AppLanguage language) {
    switch (language) {
      case AppLanguage.ru:
        return _ru;
      case AppLanguage.zh:
        return _zh;
      case AppLanguage.en:
        return _en;
    }
  }

  static void setLanguage(AppLanguage language) {
    _currentLanguage = language;
    _current = _bundleForLanguage(language);
  }

  static void setLanguageCode(String code) {
    setLanguage(AppLanguage.fromCode(code));
  }

  // App Branding
  static String get appName => _current.appName;
  static String get privateMediaLibrary => _current.privateMediaLibrary;

  // Common Actions & Labels
  static String get cancel => _current.cancel;
  static String get save => _current.save;
  static String get delete => _current.delete;
  static String get remove => _current.remove;
  static String get create => _current.create;
  static String get add => _current.add;
  static String get retry => _current.retry;
  static String get tryAgain => _current.tryAgain;
  static String get search => _current.search;
  static String get reset => _current.reset;
  static String get select => _current.select;
  static String get selectAll => _current.selectAll;
  static String get deselectAll => _current.deselectAll;
  static String get anonymous => _current.anonymous;
  static String get anonymousUser => _current.anonymousUser;
  static String get userDefault => _current.userDefault;
  static String get newAction => _current.newAction;
  static String get post => _current.post;

  // Auth / Login
  static String get welcomeToApp => _current.welcomeToApp;
  static String get signInToAccessFeed => _current.signInToAccessFeed;
  static String get usernameOrEmail => _current.usernameOrEmail;
  static String get usernameOrEmailRequired => _current.usernameOrEmailRequired;
  static String get password => _current.password;
  static String get signIn => _current.signIn;
  static String get passwordRequired => _current.passwordRequired;

  // Feed Screen
  static String get searchPinsHint => _current.searchPinsHint;
  static String get noPinsYet => _current.noPinsYet;
  static String get beTheFirstToUpload => _current.beTheFirstToUpload;
  static String get noMatchingMedia => _current.noMatchingMedia;
  static String get adjustFiltersToSeeMore => _current.adjustFiltersToSeeMore;
  static String get couldNotLoadFeed => _current.couldNotLoadFeed;
  static String get resetFilters => _current.resetFilters;
  static String get uploadPin => _current.uploadPin;
  static String get noLikedPins => _current.noLikedPins;
  static String get likedPinsFeedHint => _current.likedPinsFeedHint;
  static String get filterFeedTooltip => _current.filterFeedTooltip;

  // Filter Sheet
  static String get filter => _current.filter;
  static String get newestFirst => _current.newestFirst;
  static String get oldestFirst => _current.oldestFirst;
  static String get photos => _current.photos;
  static String get videos => _current.videos;
  static String get albums => _current.albums;
  static String get liked => _current.liked;
  static String get showHidden => _current.showHidden;
  static String get applyFilters => _current.applyFilters;

  // Pin Detail Screen
  static String get saveToGallery => _current.saveToGallery;
  static String get saveVideoToGallery => _current.saveVideoToGallery;
  static String get saving => _current.saving;
  static String get tapToZoom => _current.tapToZoom;
  static String get moreLikeThis => _current.moreLikeThis;
  static String get backToFeed => _current.backToFeed;
  static String get pinDeletedSuccess => _current.pinDeletedSuccess;
  static String get pinDeleteFailed => _current.pinDeleteFailed;
  static String get galleryPermissionRequired =>
      _current.galleryPermissionRequired;
  static String get videoSavedSuccess => _current.videoSavedSuccess;
  static String get photoSavedSuccess => _current.photoSavedSuccess;
  static String get deletePinConfirmTitle => _current.deletePinConfirmTitle;
  static String get deletePinConfirmMessage => _current.deletePinConfirmMessage;
  static String get shareLinkCopiedWeb => _current.shareLinkCopiedWeb;
  static String get likePinTooltip => _current.likePinTooltip;
  static String get unlikePinTooltip => _current.unlikePinTooltip;
  static String get saveToCollectionTooltip => _current.saveToCollectionTooltip;
  static String get sharePinTooltip => _current.sharePinTooltip;
  static String get shareAlbumTooltip => _current.shareAlbumTooltip;
  static String get editPinTooltip => _current.editPinTooltip;
  static String get deletePinTooltip => _current.deletePinTooltip;
  static String get shareLinkCopied => _current.shareLinkCopied;
  static String get preparingVideoToShare => _current.preparingVideoToShare;
  static String get preparingImageToShare => _current.preparingImageToShare;
  static String get loadingFullResolution => _current.loadingFullResolution;
  static String get failedToLoadFullImage => _current.failedToLoadFullImage;
  static String get tapToRetry => _current.tapToRetry;

  // Video Player & Offline Cache
  static String get noVideoSourceFound => _current.noVideoSourceFound;
  static String get downloadFailedCheckConnection =>
      _current.downloadFailedCheckConnection;
  static String get slowCellularConnection => _current.slowCellularConnection;
  static String get downloadAndPlayDisk => _current.downloadAndPlayDisk;
  static String get retryStream => _current.retryStream;
  static String get savingToLocalDiskOffline =>
      _current.savingToLocalDiskOffline;
  static String get cachedOffline => _current.cachedOffline;
  static String get loadingVideo => _current.loadingVideo;

  // Comments
  static String get comments => _current.comments;
  static String get noCommentsYet => _current.noCommentsYet;
  static String get addCommentHint => _current.addCommentHint;
  static String get deleteCommentConfirmTitle =>
      _current.deleteCommentConfirmTitle;
  static String get deleteCommentConfirmMessage =>
      _current.deleteCommentConfirmMessage;

  // Albums & Favourites
  static String get favourites => _current.favourites;
  static String get collections => _current.collections;
  static String get collectionsAlbums => _current.collectionsAlbums;
  static String get likes => _current.likes;
  static String get newAlbum => _current.newAlbum;
  static String get editAlbum => _current.editAlbum;
  static String get deleteAlbum => _current.deleteAlbum;
  static String get noAlbumsPromptEdit => _current.noAlbumsPromptEdit;
  static String get noLikedPinsYet => _current.noLikedPinsYet;
  static String get likePinsPrompt => _current.likePinsPrompt;
  static String get noCollectionsYet => _current.noCollectionsYet;
  static String get createCollectionPrompt => _current.createCollectionPrompt;
  static String get createAlbumsPrompt => _current.createAlbumsPrompt;
  static String get noPinsInAlbumYet => _current.noPinsInAlbumYet;
  static String get albumTitleHint => _current.albumTitleHint;
  static String get albumDescriptionHint => _current.albumDescriptionHint;
  static String get albumTitleRequired => _current.albumTitleRequired;
  static String get removeFromAlbum => _current.removeFromAlbum;
  static String get removeSelectedFromAlbumTooltip =>
      _current.removeSelectedFromAlbumTooltip;
  static String get addPins => _current.addPins;
  static String get editAlbumTooltip => _current.editAlbumTooltip;
  static String get deleteAlbumTooltip => _current.deleteAlbumTooltip;
  static String get failedToAddPinsToAlbum => _current.failedToAddPinsToAlbum;
  static String get failedToRemovePinsFromAlbum =>
      _current.failedToRemovePinsFromAlbum;

  // Album Pin Selection (AddPhotosScreen / AddPhotosToAlbumSheet)
  static String get selectPins => _current.selectPins;
  static String get noPins => _current.noPins;
  static String get noLikedPinsShort => _current.noLikedPinsShort;
  static String get noMatchingPins => _current.noMatchingPins;
  static String get allPinsInAlbum => _current.allPinsInAlbum;
  static String get albumLimitReached => _current.albumLimitReached;
  static String get adding => _current.adding;

  // Save to Album Sheet
  static String get saveToCollection => _current.saveToCollection;

  // Edit Pin Sheet
  static String get editPinTitle => _current.editPinTitle;
  static String get pinTitleLabel => _current.pinTitleLabel;
  static String get pinTitleHint => _current.pinTitleHint;
  static String get pinDescriptionLabel => _current.pinDescriptionLabel;
  static String get pinDescriptionHint => _current.pinDescriptionHint;
  static String get pinTagsLabel => _current.pinTagsLabel;
  static String get pinTagsHint => _current.pinTagsHint;
  static String get pinUpdated => _current.pinUpdated;
  static String get pinUpdateFailed => _current.pinUpdateFailed;
  static String get enterTitleForPin => _current.enterTitleForPin;

  // Hidden Pins & Albums
  static String get hidePin => _current.hidePin;
  static String get unhidePin => _current.unhidePin;
  static String get pinHiddenBadge => _current.pinHiddenBadge;
  static String get pinHiddenSuccess => _current.pinHiddenSuccess;
  static String get pinUnhiddenSuccess => _current.pinUnhiddenSuccess;
  static String get hideFromFeedPrompt => _current.hideFromFeedPrompt;
  static String get hideFromFeedDesc => _current.hideFromFeedDesc;
  static String get hideAlbumPrompt => _current.hideAlbumPrompt;
  static String get hideAlbumDesc => _current.hideAlbumDesc;
  static String get myCollections => _current.myCollections;
  static String get otherCollections => _current.otherCollections;

  // Upload Screen
  static String get createPin => _current.createPin;
  static String get createVideoPin => _current.createVideoPin;
  static String get uploadVideoPin => _current.uploadVideoPin;
  static String get selectMedia => _current.selectMedia;
  static String get photoFromGallery => _current.photoFromGallery;
  static String get takePhoto => _current.takePhoto;
  static String get videoFromGallery => _current.videoFromGallery;
  static String get recordVideo => _current.recordVideo;
  static String get chooseMedia => _current.chooseMedia;
  static String get mediaFormatHint => _current.mediaFormatHint;
  static String get generatingTags => _current.generatingTags;
  static String get copyFromLatestPin => _current.copyFromLatestPin;
  static String get noPreviousTagsFound => _current.noPreviousTagsFound;
  static String get uploadingMedia => _current.uploadingMedia;
  static String get uploadPinButton => _current.uploadPinButton;
  static String get selectMediaPrompt => _current.selectMediaPrompt;
  static String get videoNotReady => _current.videoNotReady;
  static String get enterTitlePrompt => _current.enterTitlePrompt;
  static String get pinUploadedSuccess => _current.pinUploadedSuccess;
  static String get videoUploadedSuccess => _current.videoUploadedSuccess;
  static String get uploadFailed => _current.uploadFailed;
  static String get videoFileTooLarge => _current.videoFileTooLarge;
  static String get compressingVideo => _current.compressingVideo;
  static String get optimizingVideoSize => _current.optimizingVideoSize;
  static String get addCatchyTitle => _current.addCatchyTitle;
  static String get descriptionOptional => _current.descriptionOptional;
  static String get whatIsPinAboutNotes => _current.whatIsPinAboutNotes;

  // Profile & Appearance
  static String get profileAndSettings => _current.profileAndSettings;
  static String get displayName => _current.displayName;
  static String get username => _current.username;
  static String get themeSettings => _current.themeSettings;
  static String get mode => _current.mode;
  static String get themeSystem => _current.themeSystem;
  static String get themeDark => _current.themeDark;
  static String get themeLight => _current.themeLight;
  static String get customPalette => _current.customPalette;
  static String get enableGradient => _current.enableGradient;
  static String get patternBackground => _current.patternBackground;
  static String get pins => _current.pins;
  static String get languageAndText => _current.languageAndText;
  static String get language => _current.language;
  static String get selectLanguage => _current.selectLanguage;
  static String get autoTagging => _current.autoTagging;
  static String get showLikeCounts => _current.showLikeCounts;
  static String get experimental => _current.experimental;
  static String get colorPalettes => _current.colorPalettes;
  static String get editColors => _current.editColors;
  static String get security => _current.security;
  static String get changePassword => _current.changePassword;
  static String get oldPassword => _current.oldPassword;
  static String get newPassword => _current.newPassword;
  static String get confirmNewPassword => _current.confirmNewPassword;
  static String get passwordChangedSuccess => _current.passwordChangedSuccess;
  static String get passwordsDoNotMatch => _current.passwordsDoNotMatch;
  static String get passwordTooShort => _current.passwordTooShort;
  static String get currentPasswordRequired => _current.currentPasswordRequired;
  static String get applyPalette => _current.applyPalette;
  static String get preview => _current.preview;
  static String get startColorTopLeft => _current.startColorTopLeft;
  static String get endColorBottomRight => _current.endColorBottomRight;
  static String get signOut => _current.signOut;
  static String get signOutConfirmMessage => _current.signOutConfirmMessage;
  static String get saveProfileDetails => _current.saveProfileDetails;
  static String get profileSaved => _current.profileSaved;
  static String get profilePictureUpdated => _current.profilePictureUpdated;
  static String get failedToUpdateProfile => _current.failedToUpdateProfile;

  // Server Configuration & Details
  static String get advanced => _current.advanced;
  static String get serverConfiguration => _current.serverConfiguration;
  static String get serverUrl => _current.serverUrl;
  static String get serverUrlHint => _current.serverUrlHint;
  static String get localLanUrlOptional => _current.localLanUrlOptional;
  static String get localLanUrlHint => _current.localLanUrlHint;
  static String get localLanUrlHelper => _current.localLanUrlHelper;
  static String get invalidServerUrl => _current.invalidServerUrl;
  static String get testConnection => _current.testConnection;
  static String get testingConnection => _current.testingConnection;
  static String get connectedStatus => _current.connectedStatus;
  static String get unreachableStatus => _current.unreachableStatus;
  static String get serverNotConfigured => _current.serverNotConfigured;
  static String get serverSaved => _current.serverSaved;
  static String get serverDetails => _current.serverDetails;
  static String get serviceProvider => _current.serviceProvider;
  static String get webLink => _current.webLink;
  static String get activeConnection => _current.activeConnection;
  static String get ipAddress => _current.ipAddress;
  static String get status => _current.status;
  static String get capabilities => _current.capabilities;
  static String get webSharePreviews => _current.webSharePreviews;
  static String get edgeVideoCache => _current.edgeVideoCache;
  static String get aiAutoTagging => _current.aiAutoTagging;
  static String get available => _current.available;
  static String get unavailable => _current.unavailable;
  static String get requiresCloudflareWorker =>
      _current.requiresCloudflareWorker;
  static String get changeServer => _current.changeServer;
  static String get changeServerConfirmTitle =>
      _current.changeServerConfirmTitle;
  static String get changeServerConfirmMessage =>
      _current.changeServerConfirmMessage;
  static String get directLan => _current.directLan;
  static String get remoteHttps => _current.remoteHttps;
  static String get notConfigured => _current.notConfigured;
  static String get copiedToClipboard => _current.copiedToClipboard;
  static String get albumShareRequiresWorker =>
      _current.albumShareRequiresWorker;
  static String get failedToShareFile => _current.failedToShareFile;

  // Dynamic Formatter Functions
  static String pinsCount(int count) => _current.pinsCount(count);
  static String addPinsCount(int count) => _current.addPinsCount(count);
  static String addCount(int count) => _current.addCount(count);
  static String selectedPinsCount(int count) =>
      _current.selectedPinsCount(count);
  static String uploadedAt(String date) => _current.uploadedAt(date);
  static String commentsCount(int count) => _current.commentsCount(count);
  static String searchChipLabel(String query) =>
      _current.searchChipLabel(query);
  static String removePinsFromAlbumConfirm(int count, String albumTitle) =>
      _current.removePinsFromAlbumConfirm(count, albumTitle);
  static String deleteAlbumConfirmNamed(String albumTitle) =>
      _current.deleteAlbumConfirmNamed(albumTitle);
  static String copiedTagsFromLatestPin(int count) =>
      _current.copiedTagsFromLatestPin(count);
  static String compressionPercentCompleted(int percent) =>
      _current.compressionPercentCompleted(percent);
  static String videoDurationLimitExceeded(String durationSec) =>
      _current.videoDurationLimitExceeded(durationSec);
  static String saveFailedWithReason(String reason) =>
      _current.saveFailedWithReason(reason);
  static String pickPhotoFailed(String error) =>
      _current.pickPhotoFailed(error);
  static String processVideoFailed(String error) =>
      _current.processVideoFailed(error);
  static String pickAvatarFailed(String error) =>
      _current.pickAvatarFailed(error);
  static String errorPlayingVideo(String error) =>
      _current.errorPlayingVideo(error);
  static String downloadingVideoPercent(int percent) =>
      _current.downloadingVideoPercent(percent);
  static String cachingToDiskPercent(int percent) =>
      _current.cachingToDiskPercent(percent);
  static String bufferingPercent(int percent) =>
      _current.bufferingPercent(percent);
  static String loadingVideoSeconds(int seconds) =>
      _current.loadingVideoSeconds(seconds);

  static String get addMedia => _current.addMedia;
  static String get openGallery => _current.openGallery;
  static String get camera => _current.camera;
  static String get video => _current.video;
  static String get crop => _current.crop;
  static String get regenerateTags => _current.regenerateTags;
  static String get copyRecent => _current.copyRecent;
  static String get photoFileTooLarge => _current.photoFileTooLarge;
  static String get discardDraftTitle => _current.discardDraftTitle;
  static String get discardDraftMessage => _current.discardDraftMessage;
  static String get discard => _current.discard;

  static String createPinsCount(int count) => _current.createPinsCount(count);
  static String postCount(int count) => _current.postCount(count);
  static String uploadPinsCount(int count) => _current.uploadPinsCount(count);
  static String uploadingProgress(int current, int total) =>
      _current.uploadingProgress(current, total);
  static String pinsUploadedSuccess(int count) =>
      _current.pinsUploadedSuccess(count);
  static String photoMissingTitle(int index) =>
      _current.photoMissingTitle(index);
  static String batchLimitReached(int max) => _current.batchLimitReached(max);
  static String partialUploadSummary(int uploaded, int total, int failedIndex) =>
      _current.partialUploadSummary(uploaded, total, failedIndex);
  static String discardDraftCountTitle(int count) =>
      _current.discardDraftCountTitle(count);
}
