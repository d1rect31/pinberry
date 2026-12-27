import 'app_strings_base.dart';

/// EN localized strings implementation for Pinberry.
class AppStringsEn implements AppStringsBase {
  const AppStringsEn();

  // App Branding
  @override
  String get appName => 'Pinberry';
  @override
  String get privateMediaLibrary => 'Private Media Library';

  // Common Actions & Labels
  @override
  String get cancel => 'Cancel';
  @override
  String get save => 'Save';
  @override
  String get delete => 'Delete';
  @override
  String get remove => 'Remove';
  @override
  String get create => 'Create';
  @override
  String get add => 'Add';
  @override
  String get retry => 'Retry';
  @override
  String get tryAgain => 'Try Again';
  @override
  String get search => 'Search';
  @override
  String get reset => 'Reset';
  @override
  String get select => 'Select';
  @override
  String get selectAll => 'Select All';
  @override
  String get deselectAll => 'Deselect All';
  @override
  String get anonymous => 'Anonymous';
  @override
  String get anonymousUser => 'Anonymous User';
  @override
  String get userDefault => 'U';
  @override
  String get newAction => 'New';
  @override
  String get post => 'Post';

  // Auth / Login
  @override
  String get welcomeToApp => 'Welcome to Pinberry';
  @override
  String get signInToAccessFeed => 'Sign in to access your feed';
  @override
  String get usernameOrEmail => 'Username or email';
  @override
  String get usernameOrEmailRequired => 'Please enter your username or email';
  @override
  String get password => 'Password';
  @override
  String get signIn => 'Sign In';
  @override
  String get passwordRequired => 'Please enter your password';

  // Feed Screen
  @override
  String get searchPinsHint => 'Search';
  @override
  String get noPinsYet => 'No Pins Yet';
  @override
  String get beTheFirstToUpload =>
      'Be the first to upload media to your private feed';
  @override
  String get noMatchingMedia => 'No Matching Media';
  @override
  String get adjustFiltersToSeeMore =>
      'Try adjusting or resetting your filters to see more media.';
  @override
  String get couldNotLoadFeed => 'Could not load feed';
  @override
  String get resetFilters => 'Reset Filters';
  @override
  String get uploadPin => 'Upload Pin';
  @override
  String get noLikedPins => 'No Liked Pins';
  @override
  String get likedPinsFeedHint =>
      'Pins you like by tapping the heart icon will appear here.';
  @override
  String get filterFeedTooltip => 'Filter feed';

  // Filter Sheet
  @override
  String get filter => 'Filter';
  @override
  String get newestFirst => 'Newest First';
  @override
  String get oldestFirst => 'Oldest First';
  @override
  String get photos => 'Photos';
  @override
  String get videos => 'Videos';
  @override
  String get albums => 'Albums';
  @override
  String get liked => 'Liked';
  @override
  String get showHidden => 'Show hidden';
  @override
  String get applyFilters => 'Apply Filters';

  // Pin Detail Screen
  @override
  String get saveToGallery => 'Save to Gallery';
  @override
  String get saveVideoToGallery => 'Save Video to Gallery';
  @override
  String get saving => 'Saving...';
  @override
  String get tapToZoom => 'Tap to zoom';
  @override
  String get moreLikeThis => 'More like this';
  @override
  String get backToFeed => 'Back to feed';
  @override
  String get pinDeletedSuccess => 'Pin deleted successfully.';
  @override
  String get pinDeleteFailed => 'Failed to delete pin.';
  @override
  String get galleryPermissionRequired =>
      'Gallery permission is required to save media.';
  @override
  String get videoSavedSuccess => 'Video saved to gallery';
  @override
  String get photoSavedSuccess => 'Photo saved to gallery';
  @override
  String get deletePinConfirmTitle => 'Delete Pin';
  @override
  String get deletePinConfirmMessage =>
      'Are you sure you want to delete this pin? This action cannot be undone.';
  @override
  String get shareLinkCopiedWeb => 'Share link copied to clipboard';
  @override
  String get likePinTooltip => 'Like pin';
  @override
  String get unlikePinTooltip => 'Unlike pin';
  @override
  String get saveToCollectionTooltip => 'Save to Collection';
  @override
  String get sharePinTooltip => 'Share pin';
  @override
  String get shareAlbumTooltip => 'Share album';
  @override
  String get editPinTooltip => 'Edit pin';
  @override
  String get deletePinTooltip => 'Delete pin';
  @override
  String get shareLinkCopied => 'Share link copied to clipboard';
  @override
  String get preparingVideoToShare => 'Preparing video to share...';
  @override
  String get preparingImageToShare => 'Preparing image to share...';
  @override
  String get loadingFullResolution => 'Loading full resolution...';
  @override
  String get failedToLoadFullImage => 'Failed to load full image';
  @override
  String get tapToRetry => 'Tap to retry';

  // Video Player & Offline Cache
  @override
  String get noVideoSourceFound => 'No video source found';
  @override
  String get downloadFailedCheckConnection =>
      'Download failed. Please check connection.';
  @override
  String get slowCellularConnection => 'Slow cellular connection';
  @override
  String get downloadAndPlayDisk => 'Download & Play (Disk)';
  @override
  String get retryStream => 'Retry Stream';
  @override
  String get savingToLocalDiskOffline =>
      'Saving to local disk for offline playback';
  @override
  String get cachedOffline => 'Cached Offline';
  @override
  String get loadingVideo => 'Loading video...';

  // Comments
  @override
  String get comments => 'Comments';
  @override
  String get noCommentsYet => 'No comments yet.';
  @override
  String get addCommentHint => 'Add a comment...';
  @override
  String get deleteCommentConfirmTitle => 'Delete Comment';
  @override
  String get deleteCommentConfirmMessage =>
      'Are you sure you want to delete this comment? This action cannot be undone.';

  // Albums & Favourites
  @override
  String get favourites => 'Favourites';
  @override
  String get collections => 'Collections';
  @override
  String get collectionsAlbums => 'Collections / Albums';
  @override
  String get likes => 'Likes';
  @override
  String get newAlbum => 'New Album';
  @override
  String get editAlbum => 'Edit Album';
  @override
  String get deleteAlbum => 'Delete Album';
  @override
  String get noAlbumsPromptEdit =>
      'No albums yet. Tap + New Album to create one.';
  @override
  String get noLikedPinsYet => 'No liked pins yet';
  @override
  String get likePinsPrompt =>
      'Tap the heart icon on any pin to collect it here.';
  @override
  String get noCollectionsYet => 'No collections yet';
  @override
  String get createCollectionPrompt =>
      'Create your first collection to organize your pins.';
  @override
  String get createAlbumsPrompt => 'Create albums to group and organize pins';
  @override
  String get noPinsInAlbumYet => 'No pins in this album yet';
  @override
  String get albumTitleHint => 'Album title';
  @override
  String get albumDescriptionHint => 'Description (optional)';
  @override
  String get albumTitleRequired => 'Please enter an album title';
  @override
  String get removeFromAlbum => 'Remove from Album';
  @override
  String get removeSelectedFromAlbumTooltip => 'Remove selected from album';
  @override
  String get addPins => 'Add pins';
  @override
  String get editAlbumTooltip => 'Edit album';
  @override
  String get deleteAlbumTooltip => 'Delete album';
  @override
  String get failedToAddPinsToAlbum => 'Failed to add pins to album.';
  @override
  String get failedToRemovePinsFromAlbum => 'Failed to remove pins from album.';

  // Album Pin Selection (AddPhotosScreen / AddPhotosToAlbumSheet)
  @override
  String get selectPins => 'Select pins';
  @override
  String get noPins => 'No pins';
  @override
  String get noLikedPinsShort => 'No liked pins';
  @override
  String get noMatchingPins => 'No matching pins';
  @override
  String get allPinsInAlbum => 'All your pins are already in this album';
  @override
  String get albumLimitReached => 'Album limit reached';
  @override
  String get adding => 'Adding...';

  // Save to Album Sheet
  @override
  String get saveToCollection => 'Save to Collection';

  // Edit Pin Sheet
  @override
  String get editPinTitle => 'Edit Pin';
  @override
  String get pinTitleLabel => 'Title';
  @override
  String get pinTitleHint => 'Add a title';
  @override
  String get pinDescriptionLabel => 'Description';
  @override
  String get pinDescriptionHint => 'What is this pin about?';
  @override
  String get pinTagsLabel => 'Tags';
  @override
  String get pinTagsHint => 'Type tag';
  @override
  String get pinUpdated => 'Pin updated successfully.';
  @override
  String get pinUpdateFailed => 'Failed to update pin.';
  @override
  String get enterTitleForPin => 'Please enter a title for the pin.';

  // Hidden Pins & Albums
  @override
  String get hidePin => 'Hide from feed';
  @override
  String get unhidePin => 'Unhide to feed';
  @override
  String get pinHiddenBadge => 'Hidden';
  @override
  String get pinHiddenSuccess => 'Pin is now hidden from main feed';
  @override
  String get pinUnhiddenSuccess => 'Pin is now visible in main feed';
  @override
  String get hideFromFeedPrompt => 'Hide from feed';
  @override
  String get hideFromFeedDesc =>
      'Only accessible via search, albums, or direct link';
  @override
  String get hideAlbumPrompt => 'Hide from feed';
  @override
  String get hideAlbumDesc =>
      'Only accessible via search or direct link';
  @override
  String get myCollections => 'My Collections';
  @override
  String get otherCollections => 'Community Collections';

  // Upload Screen
  @override
  String get createPin => 'Create Pin';
  @override
  String get createVideoPin => 'Create Video Pin';
  @override
  String get uploadVideoPin => 'Upload Video Pin';
  @override
  String get selectMedia => 'Select Media';
  @override
  String get photoFromGallery => 'Photo from Gallery';
  @override
  String get takePhoto => 'Take a Photo';
  @override
  String get videoFromGallery => 'Video from Gallery';
  @override
  String get recordVideo => 'Record a Video';
  @override
  String get chooseMedia => 'Tap to choose photo or video';
  @override
  String get mediaFormatHint => 'JPEG, PNG, WEBP, MP4';
  @override
  String get generatingTags => 'AI tagging...';
  @override
  String get copyFromLatestPin => 'Copy from latest pin';
  @override
  String get noPreviousTagsFound => 'No previous tags found to copy.';
  @override
  String get uploadingMedia => 'Uploading...';
  @override
  String get uploadPinButton => 'Upload Pin';
  @override
  String get selectMediaPrompt => 'Please select a photo or video first.';
  @override
  String get videoNotReady => 'Video file is not ready.';
  @override
  String get enterTitlePrompt => 'Please provide a title for this pin';
  @override
  String get pinUploadedSuccess => 'Pin uploaded';
  @override
  String get videoUploadedSuccess => 'Video uploaded';
  @override
  String get uploadFailed => 'Failed to upload pin.';
  @override
  String get videoFileTooLarge => 'Video exceeds 30 MB limit';
  @override
  String get compressingVideo => 'Compressing video (720p H.264)...';
  @override
  String get optimizingVideoSize => 'Optimizing video size...';
  @override
  String get addCatchyTitle => 'Add a catchy title';
  @override
  String get descriptionOptional => 'Description (Optional)';
  @override
  String get whatIsPinAboutNotes =>
      'What is this pin about? Add details or notes...';

  // Profile & Appearance
  @override
  String get profileAndSettings => 'Profile & Settings';
  @override
  String get displayName => 'Display Name';
  @override
  String get username => 'Username';
  @override
  String get themeSettings => 'Theme Settings';
  @override
  String get mode => 'Mode';
  @override
  String get themeSystem => 'System';
  @override
  String get themeDark => 'Dark';
  @override
  String get themeLight => 'Light';
  @override
  String get customPalette => 'Custom Palette';
  @override
  String get enableGradient => 'Enable gradient';
  @override
  String get patternBackground => 'Pattern background';
  @override
  String get pins => 'Pins';
  @override
  String get languageAndText => 'Language & Text';
  @override
  String get language => 'Language';
  @override
  String get selectLanguage => 'Select Language';
  @override
  String get autoTagging => 'Auto-tagging';
  @override
  String get showLikeCounts => 'Show like counts';
  @override
  String get experimental => 'Experimental';
  @override
  String get colorPalettes => 'Color Palettes';
  @override
  String get editColors => 'Edit Colors';
  @override
  String get security => 'Security';
  @override
  String get changePassword => 'Change Password';
  @override
  String get oldPassword => 'Current Password';
  @override
  String get newPassword => 'New Password';
  @override
  String get confirmNewPassword => 'Confirm New Password';
  @override
  String get passwordChangedSuccess => 'Password updated';
  @override
  String get passwordsDoNotMatch => 'Passwords do not match';
  @override
  String get passwordTooShort => 'Password must be at least 8 characters';
  @override
  String get currentPasswordRequired => 'Please enter your current password';
  @override
  String get applyPalette => 'Apply Palette';
  @override
  String get preview => 'Preview';
  @override
  String get startColorTopLeft => 'Start Color (Top-Left)';
  @override
  String get endColorBottomRight => 'End Color (Bottom-Right)';
  @override
  String get signOut => 'Sign Out';
  @override
  String get signOutConfirmMessage =>
      'Are you sure you want to sign out of Pinberry?';
  @override
  String get saveProfileDetails => 'Save Profile Details';
  @override
  String get profileSaved => 'Profile updated';
  @override
  String get profilePictureUpdated => 'Profile picture updated';
  @override
  String get failedToUpdateProfile => 'Failed to update profile info.';

  // Server Configuration & Details
  @override
  String get advanced => 'Advanced';
  @override
  String get serverConfiguration => 'Server configuration';
  @override
  String get serverUrl => 'Server URL';
  @override
  String get serverUrlHint => 'https://pinberry.example.com';
  @override
  String get localLanUrlOptional => 'Local LAN URL (optional)';
  @override
  String get localLanUrlHint => 'http://192.168.1.50:8090';
  @override
  String get localLanUrlHelper =>
      'Used automatically on home Wi-Fi for direct transfers';
  @override
  String get invalidServerUrl => 'Enter a valid http:// or https:// URL';
  @override
  String get testConnection => 'Test connection';
  @override
  String get testingConnection => 'Testing...';
  @override
  String get connectedStatus => 'Connected';
  @override
  String get unreachableStatus => 'Unreachable';
  @override
  String get serverNotConfigured => 'Configure a server URL to sign in';
  @override
  String get serverSaved => 'Server updated';
  @override
  String get serverDetails => 'Server details';
  @override
  String get serviceProvider => 'Service provider';
  @override
  String get webLink => 'Web link';
  @override
  String get activeConnection => 'Connection';
  @override
  String get ipAddress => 'IP address';
  @override
  String get status => 'Status';
  @override
  String get capabilities => 'Capabilities';
  @override
  String get webSharePreviews => 'Web share previews';
  @override
  String get edgeVideoCache => 'Edge video caching';
  @override
  String get aiAutoTagging => 'AI auto-tagging';
  @override
  String get available => 'Available';
  @override
  String get unavailable => 'Unavailable';
  @override
  String get requiresCloudflareWorker => 'Requires Cloudflare Worker';
  @override
  String get changeServer => 'Change server';
  @override
  String get changeServerConfirmTitle => 'Change server';
  @override
  String get changeServerConfirmMessage =>
      'This will sign you out and clear cached media so you can connect to a different server.';
  @override
  String get directLan => 'Local LAN';
  @override
  String get remoteHttps => 'Remote HTTPS';
  @override
  String get notConfigured => 'Not configured';
  @override
  String get copiedToClipboard => 'Copied to clipboard';
  @override
  String get albumShareRequiresWorker =>
      'Album link sharing requires a Cloudflare Worker gateway';
  @override
  String get failedToShareFile => 'Could not prepare media file for sharing';
  @override
  String get addMedia => 'Add media';
  @override
  String get openGallery => 'Open gallery';
  @override
  String get camera => 'Camera';
  @override
  String get video => 'Video';
  @override
  String get crop => 'Crop';
  @override
  String get regenerateTags => 'Regenerate tags';
  @override
  String get copyRecent => 'Copy recent';
  @override
  String get photoFileTooLarge => 'Photo exceeds 21 MB limit';
  @override
  String get discardDraftTitle => 'Discard draft?';
  @override
  String get discardDraftMessage =>
      'Your selected items and edits will be cleared.';
  @override
  String get discard => 'Discard';

  // Dynamic Formatter Functions
  @override
  String createPinsCount(int count) => 'Create $count pins';
  @override
  String postCount(int count) => 'Post ($count)';
  @override
  String uploadPinsCount(int count) => 'Upload $count pins';
  @override
  String uploadingProgress(int current, int total) =>
      'Uploading $current of $total';
  @override
  String pinsUploadedSuccess(int count) => '$count pins uploaded';
  @override
  String photoMissingTitle(int index) => 'Photo #$index is missing a title';
  @override
  String batchLimitReached(int max) => 'Maximum $max items per batch';
  @override
  String partialUploadSummary(int uploaded, int total, int failedIndex) =>
      'Uploaded $uploaded of $total. Item #$failedIndex failed — tap Post to retry.';
  @override
  String discardDraftCountTitle(int count) => 'Discard $count unsaved pins?';
  @override
  String pinsCount(int count) => '$count ${count == 1 ? 'pin' : 'pins'}';
  @override
  String addPinsCount(int count) => 'Add $count ${count == 1 ? 'pin' : 'pins'}';
  @override
  String addCount(int count) => 'Add ($count)';
  @override
  String selectedPinsCount(int count) => '$count selected';
  @override
  String uploadedAt(String date) => 'Uploaded $date';
  @override
  String commentsCount(int count) =>
      '$count ${count == 1 ? 'comment' : 'comments'}';
  @override
  String searchChipLabel(String query) => 'Search: "$query"';
  @override
  String removePinsFromAlbumConfirm(int count, String albumTitle) =>
      'Remove $count ${count == 1 ? 'pin' : 'pins'} from "$albumTitle"? They will remain in your feed.';
  @override
  String deleteAlbumConfirmNamed(String albumTitle) =>
      'Are you sure you want to delete "$albumTitle"? Pins inside will not be deleted from your feed.';
  @override
  String copiedTagsFromLatestPin(int count) =>
      'Copied $count tags from latest pin';
  @override
  String compressionPercentCompleted(int percent) => '$percent% completed';
  @override
  String videoDurationLimitExceeded(String durationSec) =>
      'Video must be 30 seconds or less';
  @override
  String saveFailedWithReason(String reason) => 'Failed to save: $reason';
  @override
  String pickPhotoFailed(String error) => 'Failed to pick photo: $error';
  @override
  String processVideoFailed(String error) => 'Failed to process video: $error';
  @override
  String pickAvatarFailed(String error) => 'Failed to pick avatar: $error';
  @override
  String errorPlayingVideo(String error) => 'Error playing video: $error';
  @override
  String downloadingVideoPercent(int percent) =>
      'Downloading video ($percent%)...';
  @override
  String cachingToDiskPercent(int percent) => 'Caching to disk ($percent%)';
  @override
  String bufferingPercent(int percent) => 'Buffering ($percent%)';
  @override
  String loadingVideoSeconds(int seconds) => 'Loading video (${seconds}s)...';
}
