import 'app_strings_base.dart';

/// ZH localized strings implementation for Pinberry.
class AppStringsZh implements AppStringsBase {
  const AppStringsZh();

  // App Branding
  @override
  String get appName => 'Pinberry';
  @override
  String get privateMediaLibrary => '私密媒体库';

  // Common Actions & Labels
  @override
  String get cancel => '取消';
  @override
  String get save => '保存';
  @override
  String get delete => '删除';
  @override
  String get remove => '移除';
  @override
  String get create => '创建';
  @override
  String get add => '添加';
  @override
  String get retry => '重试';
  @override
  String get tryAgain => '再试一次';
  @override
  String get search => '搜索';
  @override
  String get reset => '重置';
  @override
  String get select => '选择';
  @override
  String get selectAll => '全选';
  @override
  String get deselectAll => '取消全选';
  @override
  String get anonymous => '匿名';
  @override
  String get anonymousUser => '匿名用户';
  @override
  String get userDefault => '用';
  @override
  String get newAction => '新建';
  @override
  String get post => '发送';

  // Auth / Login
  @override
  String get welcomeToApp => '欢迎来到 Pinberry';
  @override
  String get signInToAccessFeed => '登录以访问私密动态';
  @override
  String get usernameOrEmail => '用户名或邮箱';
  @override
  String get usernameOrEmailRequired => '请输入您的用户名或邮箱';
  @override
  String get password => '密码';
  @override
  String get signIn => '登录';
  @override
  String get passwordRequired => '请输入您的密码';

  // Feed Screen
  @override
  String get searchPinsHint => '搜索 Pin...';
  @override
  String get noPinsYet => '暂无 Pin';
  @override
  String get beTheFirstToUpload => '率先上传媒体到您的私密动态';
  @override
  String get noMatchingMedia => '未找到匹配的媒体';
  @override
  String get adjustFiltersToSeeMore => '尝试调整或重置筛选条件以查看更多媒体。';
  @override
  String get couldNotLoadFeed => '无法加载动态';
  @override
  String get resetFilters => '重置筛选';
  @override
  String get uploadPin => '上传 Pin';
  @override
  String get noLikedPins => '无喜爱的 Pin';
  @override
  String get likedPinsFeedHint => '点击爱心图标点赞的 Pin 将显示在这里。';
  @override
  String get filterFeedTooltip => '筛选动态';

  // Filter Sheet
  @override
  String get filter => '筛选';
  @override
  String get newestFirst => '最新优先';
  @override
  String get oldestFirst => '最早优先';
  @override
  String get photos => '照片';
  @override
  String get videos => '视频';
  @override
  String get albums => '专辑';
  @override
  String get liked => '喜爱的';
  @override
  String get showHidden => '显示已隐藏';
  @override
  String get applyFilters => '应用筛选';

  // Pin Detail Screen
  @override
  String get saveToGallery => '保存到相册';
  @override
  String get saveVideoToGallery => '保存视频到相册';
  @override
  String get saving => '正在保存...';
  @override
  String get tapToZoom => '点击缩放';
  @override
  String get moreLikeThis => '更多类似内容';
  @override
  String get backToFeed => '返回主页';
  @override
  String get pinDeletedSuccess => 'Pin 已成功删除。';
  @override
  String get pinDeleteFailed => '删除 Pin 失败。';
  @override
  String get galleryPermissionRequired => '保存媒体需要相册访问权限。';
  @override
  String get videoSavedSuccess => '视频已保存到相册';
  @override
  String get photoSavedSuccess => '照片已保存到相册';
  @override
  String get deletePinConfirmTitle => '删除 Pin';
  @override
  String get deletePinConfirmMessage => '您确定要删除此 Pin 吗？此操作无法撤销。';
  @override
  String get shareLinkCopiedWeb => '分享链接已复制到剪贴板';
  @override
  String get likePinTooltip => '点赞 Pin';
  @override
  String get unlikePinTooltip => '取消点赞 Pin';
  @override
  String get saveToCollectionTooltip => '保存到收藏';
  @override
  String get sharePinTooltip => '分享 Pin';
  @override
  String get shareAlbumTooltip => '分享相册';
  @override
  String get editPinTooltip => '编辑 Pin';
  @override
  String get deletePinTooltip => '删除 Pin';
  @override
  String get shareLinkCopied => '分享链接已复制到剪贴板';
  @override
  String get preparingVideoToShare => '正在准备分享视频...';
  @override
  String get preparingImageToShare => '正在准备分享图片...';
  @override
  String get loadingFullResolution => '正在加载完整分辨率...';
  @override
  String get failedToLoadFullImage => '加载完整图片失败';
  @override
  String get tapToRetry => '点击重试';

  // Video Player & Offline Cache
  @override
  String get noVideoSourceFound => '未找到视频源';
  @override
  String get downloadFailedCheckConnection => '下载失败，请检查网络连接。';
  @override
  String get slowCellularConnection => '蜂窝网络较慢';
  @override
  String get downloadAndPlayDisk => '下载并播放 (磁盘)';
  @override
  String get retryStream => '重试流播放';
  @override
  String get savingToLocalDiskOffline => '正在保存到本地磁盘以供离线播放';
  @override
  String get cachedOffline => '已离线缓存';
  @override
  String get loadingVideo => '正在加载视频...';

  // Comments
  @override
  String get comments => '评论';
  @override
  String get noCommentsYet => '暂无评论。';
  @override
  String get addCommentHint => '添加评论...';
  @override
  String get deleteCommentConfirmTitle => '删除评论';
  @override
  String get deleteCommentConfirmMessage => '您确定要删除此评论吗？此操作无法撤销。';

  // Albums & Favourites
  @override
  String get favourites => '收藏';
  @override
  String get collections => '专辑集';
  @override
  String get collectionsAlbums => '合集 / 专辑';
  @override
  String get likes => '喜欢';
  @override
  String get newAlbum => '新建专辑';
  @override
  String get editAlbum => '编辑专辑';
  @override
  String get deleteAlbum => '删除专辑';
  @override
  String get noAlbumsPromptEdit => '暂无专辑。点击 + 新建专辑创建。';
  @override
  String get noLikedPinsYet => '暂无喜爱的 Pin';
  @override
  String get likePinsPrompt => '点击任何 Pin 上的爱心图标即可在此收集。';
  @override
  String get noCollectionsYet => '暂无合集';
  @override
  String get createCollectionPrompt => '创建您的第一个合集以整理您的 Pin。';
  @override
  String get createAlbumsPrompt => '创建专辑以对 Pin 进行分组和整理';
  @override
  String get noPinsInAlbumYet => '此专辑中暂无 Pin。';
  @override
  String get albumTitleHint => '专辑标题';
  @override
  String get albumDescriptionHint => '描述（可选）';
  @override
  String get albumTitleRequired => '请输入专辑标题';
  @override
  String get removeFromAlbum => '从专辑中移除';
  @override
  String get removeSelectedFromAlbumTooltip => '从专辑中移除所选';
  @override
  String get addPins => '添加 Pin';
  @override
  String get editAlbumTooltip => '编辑专辑';
  @override
  String get deleteAlbumTooltip => '删除专辑';
  @override
  String get failedToAddPinsToAlbum => '添加 Pin 到专辑失败。';
  @override
  String get failedToRemovePinsFromAlbum => '从专辑中移除 Pin 失败。';

  // Album Pin Selection (AddPhotosScreen / AddPhotosToAlbumSheet)
  @override
  String get selectPins => '选择 Pin';
  @override
  String get noPins => '无 Pin';
  @override
  String get noLikedPinsShort => '无喜爱的 Pin';
  @override
  String get noMatchingPins => '无匹配的 Pin';
  @override
  String get allPinsInAlbum => '您的所有 Pin 都已在此专辑中';
  @override
  String get albumLimitReached => '已达到专辑上限';
  @override
  String get adding => '正在添加...';

  // Save to Album Sheet
  @override
  String get saveToCollection => '保存到合集';

  // Edit Pin Sheet
  @override
  String get editPinTitle => '编辑 Pin';
  @override
  String get pinTitleLabel => '标题';
  @override
  String get pinTitleHint => '添加标题';
  @override
  String get pinDescriptionLabel => '描述';
  @override
  String get pinDescriptionHint => '这个 Pin 是关于什么的？';
  @override
  String get pinTagsLabel => '标签';
  @override
  String get pinTagsHint => '输入标签';
  @override
  String get pinUpdated => 'Pin 更新成功。';
  @override
  String get pinUpdateFailed => '更新 Pin 失败。';
  @override
  String get enterTitleForPin => '请输入 Pin 的标题。';

  // Hidden Pins & Albums
  @override
  String get hidePin => '从主页隐藏';
  @override
  String get unhidePin => '在主页显示';
  @override
  String get pinHiddenBadge => '已隐藏';
  @override
  String get pinHiddenSuccess => 'Pin 已从主页信息流隐藏';
  @override
  String get pinUnhiddenSuccess => 'Pin 已恢复在主页信息流显示';
  @override
  String get hideFromFeedPrompt => '从主页隐藏';
  @override
  String get hideFromFeedDesc =>
      '仅可通过搜索、收藏夹或直达链接查看';
  @override
  String get hideAlbumPrompt => '从主页隐藏';
  @override
  String get hideAlbumDesc =>
      '仅可通过搜索或直达链接查看';
  @override
  String get myCollections => '我的收藏夹';
  @override
  String get otherCollections => '社区收藏夹';

  // Upload Screen
  @override
  String get createPin => '创建 Pin';
  @override
  String get createVideoPin => '创建视频 Pin';
  @override
  String get uploadVideoPin => '上传视频 Pin';
  @override
  String get selectMedia => '选择媒体';
  @override
  String get photoFromGallery => '从相册选取照片';
  @override
  String get takePhoto => '拍照';
  @override
  String get videoFromGallery => '从相册选取视频';
  @override
  String get recordVideo => '录制视频';
  @override
  String get chooseMedia => '点击选择照片或视频';
  @override
  String get mediaFormatHint => 'JPEG, PNG, WEBP, MP4';
  @override
  String get generatingTags => 'AI 正在生成标签...';
  @override
  String get copyFromLatestPin => '复制最新 Pin 的标签';
  @override
  String get noPreviousTagsFound => '未找到可复制的以往标签。';
  @override
  String get uploadingMedia => '正在上传...';
  @override
  String get uploadPinButton => '上传 Pin';
  @override
  String get selectMediaPrompt => '请先选择照片或视频。';
  @override
  String get videoNotReady => '视频文件未就绪。';
  @override
  String get enterTitlePrompt => '请为此 Pin 提供标题';
  @override
  String get pinUploadedSuccess => 'Pin 已上传';
  @override
  String get videoUploadedSuccess => '视频已上传';
  @override
  String get uploadFailed => '上传 Pin 失败。';
  @override
  String get videoFileTooLarge => '视频大小超过 30 MB 限制';
  @override
  String get compressingVideo => '正在压缩视频 (720p H.264)...';
  @override
  String get optimizingVideoSize => '正在优化视频大小...';
  @override
  String get addCatchyTitle => '添加引人入胜的标题';
  @override
  String get descriptionOptional => '描述（可选）';
  @override
  String get whatIsPinAboutNotes => '这个 Pin 是关于什么的？添加详细信息或备注...';

  // Profile & Appearance
  @override
  String get profileAndSettings => '个人资料与设置';
  @override
  String get displayName => '显示名称';
  @override
  String get username => '用户名';
  @override
  String get themeSettings => '主题设置';
  @override
  String get mode => '模式';
  @override
  String get themeSystem => '跟随系统';
  @override
  String get themeDark => '深色';
  @override
  String get themeLight => '浅色';
  @override
  String get customPalette => '自定义调色板';
  @override
  String get enableGradient => '启用渐变';
  @override
  String get patternBackground => '背景图案';
  @override
  String get pins => '图钉';
  @override
  String get languageAndText => '语言与文字';
  @override
  String get language => '语言';
  @override
  String get selectLanguage => '选择语言';
  @override
  String get autoTagging => '自动标签';
  @override
  String get showLikeCounts => '显示点赞数';
  @override
  String get experimental => '实验性';
  @override
  String get colorPalettes => '调色板';
  @override
  String get editColors => '编辑颜色';
  @override
  String get security => '安全设置';
  @override
  String get changePassword => '修改密码';
  @override
  String get oldPassword => '当前密码';
  @override
  String get newPassword => '新密码';
  @override
  String get confirmNewPassword => '确认新密码';
  @override
  String get passwordChangedSuccess => '密码已修改';
  @override
  String get passwordsDoNotMatch => '两次输入的密码不一致';
  @override
  String get passwordTooShort => '密码长度不能少于 8 个字符';
  @override
  String get currentPasswordRequired => '请输入当前密码';
  @override
  String get applyPalette => '应用调色板';
  @override
  String get preview => '预览';
  @override
  String get startColorTopLeft => '起始颜色（左上）';
  @override
  String get endColorBottomRight => '结束颜色（右下）';
  @override
  String get signOut => '退出登录';
  @override
  String get signOutConfirmMessage => '您确定要退出 Pinberry 登录吗？';
  @override
  String get saveProfileDetails => '保存个人资料';
  @override
  String get profileSaved => '个人资料已更新';
  @override
  String get profilePictureUpdated => '头像已更新';
  @override
  String get failedToUpdateProfile => '更新个人资料失败。';

  // Server Configuration & Details
  @override
  String get advanced => '高级';
  @override
  String get serverConfiguration => '服务器配置';
  @override
  String get serverUrl => '服务器地址';
  @override
  String get serverUrlHint => 'https://pinberry.example.com';
  @override
  String get localLanUrlOptional => '本地局域网地址（可选）';
  @override
  String get localLanUrlHint => 'http://192.168.1.50:8090';
  @override
  String get localLanUrlHelper => '连接家庭 Wi-Fi 时自动直连以提升传输速度';
  @override
  String get invalidServerUrl => '请输入有效的 http:// 或 https:// 地址';
  @override
  String get testConnection => '测试连接';
  @override
  String get testingConnection => '正在测试...';
  @override
  String get connectedStatus => '已连接';
  @override
  String get unreachableStatus => '无法连接';
  @override
  String get serverNotConfigured => '请先配置服务器地址以登录';
  @override
  String get serverSaved => '服务器已更新';
  @override
  String get serverDetails => '服务器详情';
  @override
  String get serviceProvider => '服务提供方';
  @override
  String get webLink => '网页链接';
  @override
  String get activeConnection => '当前连接';
  @override
  String get ipAddress => 'IP 地址';
  @override
  String get status => '状态';
  @override
  String get capabilities => '支持的功能';
  @override
  String get webSharePreviews => '网页分享预览';
  @override
  String get edgeVideoCache => '边缘视频缓存';
  @override
  String get aiAutoTagging => 'AI 自动标签';
  @override
  String get available => '可用';
  @override
  String get unavailable => '不可用';
  @override
  String get requiresCloudflareWorker => '需要 Cloudflare Worker';
  @override
  String get changeServer => '切换服务器';
  @override
  String get changeServerConfirmTitle => '切换服务器';
  @override
  String get changeServerConfirmMessage => '此操作将退出当前账号并清除本地缓存，以便连接到新的服务器。';
  @override
  String get directLan => '本地局域网';
  @override
  String get remoteHttps => '远程 HTTPS';
  @override
  String get notConfigured => '未配置';
  @override
  String get copiedToClipboard => '已复制';
  @override
  String get albumShareRequiresWorker => '分享合集链接需要 Cloudflare Worker 网关';
  @override
  String get failedToShareFile => '无法准备要分享的媒体文件';
  @override
  String get addMedia => '添加媒体';
  @override
  String get openGallery => '打开相册';
  @override
  String get camera => '相机';
  @override
  String get video => '视频';
  @override
  String get crop => '裁剪';
  @override
  String get regenerateTags => '重新生成标签';
  @override
  String get copyRecent => '复制最近';
  @override
  String get photoFileTooLarge => '图片超过 21 MB 限制';
  @override
  String get discardDraftTitle => '放弃草稿？';
  @override
  String get discardDraftMessage => '已选内容和编辑将被清空。';
  @override
  String get discard => '放弃';

  // Dynamic Formatter Functions
  @override
  String createPinsCount(int count) => '创建 $count 个 Pin';
  @override
  String postCount(int count) => '发布 ($count)';
  @override
  String uploadPinsCount(int count) => '上传 $count 个 Pin';
  @override
  String uploadingProgress(int current, int total) => '正在上传 $current / $total';
  @override
  String pinsUploadedSuccess(int count) => '已上传 $count 个 Pin';
  @override
  String photoMissingTitle(int index) => '第 $index 张图片缺少标题';
  @override
  String batchLimitReached(int max) => '单次最多上传 $max 项';
  @override
  String partialUploadSummary(int uploaded, int total, int failedIndex) =>
      '已上传 $uploaded / $total。第 $failedIndex 项失败，点击发布可重试。';
  @override
  String discardDraftCountTitle(int count) => '放弃 $count 个未保存的 Pin？';
  @override
  String pinsCount(int count) => '$count 个 Pin';
  @override
  String addPinsCount(int count) => '添加 $count 个 Pin';
  @override
  String addCount(int count) => '添加 ($count)';
  @override
  String selectedPinsCount(int count) => '已选择 $count 个';
  @override
  String uploadedAt(String date) => '上传于 $date';
  @override
  String commentsCount(int count) => '$count 条评论';
  @override
  String searchChipLabel(String query) => '搜索: "$query"';
  @override
  String removePinsFromAlbumConfirm(int count, String albumTitle) =>
      '确定从 "$albumTitle" 中移除 $count 个 Pin 吗？它们仍将保留在您的动态中。';
  @override
  String deleteAlbumConfirmNamed(String albumTitle) =>
      '确定要删除 "$albumTitle" 吗？其中的 Pin 不会从您的动态中删除。';
  @override
  String copiedTagsFromLatestPin(int count) => '已从最新 Pin 复制 $count 个标签';
  @override
  String compressionPercentCompleted(int percent) => '已完成 $percent%';
  @override
  String videoDurationLimitExceeded(String durationSec) => '视频时长不能超过 30 秒';
  @override
  String saveFailedWithReason(String reason) => '保存失败：$reason';
  @override
  String pickPhotoFailed(String error) => '选取照片失败：$error';
  @override
  String processVideoFailed(String error) => '处理视频失败：$error';
  @override
  String pickAvatarFailed(String error) => '选取头像失败：$error';
  @override
  String errorPlayingVideo(String error) => '视频播放错误：$error';
  @override
  String downloadingVideoPercent(int percent) => '正在下载视频 ($percent%)...';
  @override
  String cachingToDiskPercent(int percent) => '正在缓存到磁盘 ($percent%)';
  @override
  String bufferingPercent(int percent) => '正在缓冲 ($percent%)';
  @override
  String loadingVideoSeconds(int seconds) => '正在加载视频 ($seconds 秒)...';
}
