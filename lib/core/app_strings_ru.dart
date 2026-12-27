import 'app_strings_base.dart';

/// RU localized strings implementation for Pinberry.
class AppStringsRu implements AppStringsBase {
  const AppStringsRu();

  // Russian pluralization helper
  static String _pluralRu(int n, String one, String few, String many) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod100 >= 11 && mod100 <= 19) return '$n $many';
    if (mod10 == 1) return '$n $one';
    if (mod10 >= 2 && mod10 <= 4) return '$n $few';
    return '$n $many';
  }

  // App Branding
  @override
  String get appName => 'Pinberry';
  @override
  String get privateMediaLibrary => 'Приватная медиатека';

  // Common Actions & Labels
  @override
  String get cancel => 'Отмена';
  @override
  String get save => 'Сохранить';
  @override
  String get delete => 'Удалить';
  @override
  String get remove => 'Убрать';
  @override
  String get create => 'Создать';
  @override
  String get add => 'Добавить';
  @override
  String get retry => 'Повторить';
  @override
  String get tryAgain => 'Попробовать снова';
  @override
  String get search => 'Поиск';
  @override
  String get reset => 'Сбросить';
  @override
  String get select => 'Выбрать';
  @override
  String get selectAll => 'Выбрать все';
  @override
  String get deselectAll => 'Снять выбор';
  @override
  String get anonymous => 'Аноним';
  @override
  String get anonymousUser => 'Анонимный пользователь';
  @override
  String get userDefault => 'П';
  @override
  String get newAction => 'Новый';
  @override
  String get post => 'Отправить';

  // Auth / Login
  @override
  String get welcomeToApp => 'Добро пожаловать в Pinberry';
  @override
  String get signInToAccessFeed => 'Войдите для доступа к ленте';
  @override
  String get usernameOrEmail => 'Имя пользователя или эл. почта';
  @override
  String get usernameOrEmailRequired =>
      'Пожалуйста, введите имя пользователя или эл. почту';
  @override
  String get password => 'Пароль';
  @override
  String get signIn => 'Войти';
  @override
  String get passwordRequired => 'Пожалуйста, введите пароль';

  // Feed Screen
  @override
  String get searchPinsHint => 'Поиск пинов...';
  @override
  String get noPinsYet => 'Пока нет пинов';
  @override
  String get beTheFirstToUpload =>
      'Станьте первым, кто загрузит медиа в приватную ленту';
  @override
  String get noMatchingMedia => 'Ничего не найдено';
  @override
  String get adjustFiltersToSeeMore =>
      'Попробуйте изменить или сбросить фильтры, чтобы увидеть больше.';
  @override
  String get couldNotLoadFeed => 'Не удалось загрузить ленту';
  @override
  String get resetFilters => 'Сбросить фильтры';
  @override
  String get uploadPin => 'Загрузить пин';
  @override
  String get noLikedPins => 'Нет понравившихся пинов';
  @override
  String get likedPinsFeedHint =>
      'Пины, которые вы отметили сердечком, появятся здесь.';
  @override
  String get filterFeedTooltip => 'Фильтр ленты';

  // Filter Sheet
  @override
  String get filter => 'Фильтр';
  @override
  String get newestFirst => 'Сначала новые';
  @override
  String get oldestFirst => 'Сначала старые';
  @override
  String get photos => 'Фотографии';
  @override
  String get videos => 'Видео';
  @override
  String get albums => 'Альбомы';
  @override
  String get liked => 'Понравившиеся';
  @override
  String get showHidden => 'Показать скрытые';
  @override
  String get applyFilters => 'Применить фильтры';

  // Pin Detail Screen
  @override
  String get saveToGallery => 'Сохранить в галерею';
  @override
  String get saveVideoToGallery => 'Сохранить видео в галерею';
  @override
  String get saving => 'Сохранение...';
  @override
  String get tapToZoom => 'Нажмите для приближения';
  @override
  String get moreLikeThis => 'Похожие пины';
  @override
  String get backToFeed => 'К ленте';
  @override
  String get pinDeletedSuccess => 'Пин успешно удален.';
  @override
  String get pinDeleteFailed => 'Не удалось удалить пин.';
  @override
  String get galleryPermissionRequired =>
      'Для сохранения медиа требуется доступ к галерее.';
  @override
  String get videoSavedSuccess => 'Видео сохранено в галерею';
  @override
  String get photoSavedSuccess => 'Фото сохранено в галерею';
  @override
  String get deletePinConfirmTitle => 'Удалить пин';
  @override
  String get deletePinConfirmMessage =>
      'Вы уверены, что хотите удалить этот пин? Это действие нельзя отменить.';
  @override
  String get shareLinkCopiedWeb =>
      'Ссылка для отправки скопирована в буфер обмена';
  @override
  String get likePinTooltip => 'Нравится';
  @override
  String get unlikePinTooltip => 'Не нравится';
  @override
  String get saveToCollectionTooltip => 'Сохранить в коллекцию';
  @override
  String get sharePinTooltip => 'Поделиться пином';
  @override
  String get shareAlbumTooltip => 'Поделиться альбомом';
  @override
  String get editPinTooltip => 'Редактировать пин';
  @override
  String get deletePinTooltip => 'Удалить пин';
  @override
  String get shareLinkCopied => 'Ссылка скопирована в буфер обмена';
  @override
  String get preparingVideoToShare => 'Подготовка видео для отправки...';
  @override
  String get preparingImageToShare => 'Подготовка изображения для отправки...';
  @override
  String get loadingFullResolution => 'Загрузка полного разрешения...';
  @override
  String get failedToLoadFullImage =>
      'Не удалось загрузить изображение в полном качестве';
  @override
  String get tapToRetry => 'Нажмите для повтора';

  // Video Player & Offline Cache
  @override
  String get noVideoSourceFound => 'Источник видео не найден';
  @override
  String get downloadFailedCheckConnection =>
      'Ошибка загрузки. Проверьте подключение.';
  @override
  String get slowCellularConnection => 'Медленное мобильное соединение';
  @override
  String get downloadAndPlayDisk => 'Скачать и воспроизвести (Диск)';
  @override
  String get retryStream => 'Повторить поток';
  @override
  String get savingToLocalDiskOffline =>
      'Сохранение на диск для офлайн-просмотра';
  @override
  String get cachedOffline => 'Сохранено офлайн';
  @override
  String get loadingVideo => 'Загрузка видео...';

  // Comments
  @override
  String get comments => 'Комментарии';
  @override
  String get noCommentsYet => 'Пока нет комментариев.';
  @override
  String get addCommentHint => 'Добавить комментарий...';
  @override
  String get deleteCommentConfirmTitle => 'Удалить комментарий';
  @override
  String get deleteCommentConfirmMessage =>
      'Вы уверены, что хотите удалить этот комментарий? Это действие нельзя отменить.';

  // Albums & Favourites
  @override
  String get favourites => 'Избранное';
  @override
  String get collections => 'Коллекции';
  @override
  String get collectionsAlbums => 'Коллекции / Альбомы';
  @override
  String get likes => 'Нравится';
  @override
  String get newAlbum => 'Новый альбом';
  @override
  String get editAlbum => 'Редактировать альбом';
  @override
  String get deleteAlbum => 'Удалить альбом';
  @override
  String get noAlbumsPromptEdit =>
      'Пока нет альбомов. Нажмите + Новый альбом, чтобы создать.';
  @override
  String get noLikedPinsYet => 'Пока нет понравившихся пинов';
  @override
  String get likePinsPrompt =>
      'Нажмите значок сердечка на любом пине, чтобы сохранить его сюда.';
  @override
  String get noCollectionsYet => 'Пока нет коллекций';
  @override
  String get createCollectionPrompt =>
      'Создайте свою первую коллекцию, чтобы упорядочить пины.';
  @override
  String get createAlbumsPrompt =>
      'Создавайте альбомы для группировки и организации пинов';
  @override
  String get noPinsInAlbumYet => 'В этом альбоме пока нет пинов.';
  @override
  String get albumTitleHint => 'Название альбома';
  @override
  String get albumDescriptionHint => 'Описание (необязательно)';
  @override
  String get albumTitleRequired => 'Пожалуйста, введите название альбома';
  @override
  String get removeFromAlbum => 'Убрать из альбома';
  @override
  String get removeSelectedFromAlbumTooltip => 'Убрать выбранные из альбома';
  @override
  String get addPins => 'Добавить пины';
  @override
  String get editAlbumTooltip => 'Редактировать альбом';
  @override
  String get deleteAlbumTooltip => 'Удалить альбом';
  @override
  String get failedToAddPinsToAlbum => 'Не удалось добавить пины в альбом.';
  @override
  String get failedToRemovePinsFromAlbum =>
      'Не удалось убрать пины из альбома.';

  // Album Pin Selection (AddPhotosScreen / AddPhotosToAlbumSheet)
  @override
  String get selectPins => 'Выберите пины';
  @override
  String get noPins => 'Нет пинов';
  @override
  String get noLikedPinsShort => 'Нет понравившихся пинов';
  @override
  String get noMatchingPins => 'Нет подходящих пинов';
  @override
  String get allPinsInAlbum => 'Все ваши пины уже добавлены в этот альбом';
  @override
  String get albumLimitReached => 'Достигнут лимит альбома';
  @override
  String get adding => 'Добавление...';

  // Save to Album Sheet
  @override
  String get saveToCollection => 'Сохранить в коллекцию';

  // Edit Pin Sheet
  @override
  String get editPinTitle => 'Редактировать пин';
  @override
  String get pinTitleLabel => 'Название';
  @override
  String get pinTitleHint => 'Добавьте название';
  @override
  String get pinDescriptionLabel => 'Описание';
  @override
  String get pinDescriptionHint => 'О чем этот пин?';
  @override
  String get pinTagsLabel => 'Теги';
  @override
  String get pinTagsHint => 'Введите тег';
  @override
  String get pinUpdated => 'Пин успешно обновлен.';
  @override
  String get pinUpdateFailed => 'Не удалось обновить пин.';
  @override
  String get enterTitleForPin => 'Пожалуйста, введите название пина.';

  // Hidden Pins & Albums
  @override
  String get hidePin => 'Скрыть из ленты';
  @override
  String get unhidePin => 'Вернуть в ленту';
  @override
  String get pinHiddenBadge => 'Скрыто';
  @override
  String get pinHiddenSuccess => 'Пин скрыт из общей ленты';
  @override
  String get pinUnhiddenSuccess => 'Пин снова отображается в ленте';
  @override
  String get hideFromFeedPrompt => 'Скрыть из ленты';
  @override
  String get hideFromFeedDesc =>
      'Доступен только через поиск, в альбомах или по прямой ссылке';
  @override
  String get hideAlbumPrompt => 'Скрыть из ленты';
  @override
  String get hideAlbumDesc =>
      'Доступен только через поиск или по прямой ссылке';
  @override
  String get myCollections => 'Мои коллекции';
  @override
  String get otherCollections => 'Коллекции сообщества';

  // Upload Screen
  @override
  String get createPin => 'Создать пин';
  @override
  String get createVideoPin => 'Создать видео-пин';
  @override
  String get uploadVideoPin => 'Загрузить видео-пин';
  @override
  String get selectMedia => 'Выбрать медиа';
  @override
  String get photoFromGallery => 'Фото из галереи';
  @override
  String get takePhoto => 'Сделать фото';
  @override
  String get videoFromGallery => 'Видео из галереи';
  @override
  String get recordVideo => 'Записать видео';
  @override
  String get chooseMedia => 'Выберите фото или видео';
  @override
  String get mediaFormatHint => 'JPEG, PNG, WEBP, MP4';
  @override
  String get generatingTags => 'AI тегирование...';
  @override
  String get copyFromLatestPin => 'Скопировать из последнего пина';
  @override
  String get noPreviousTagsFound =>
      'Предыдущие теги для копирования не найдены.';
  @override
  String get uploadingMedia => 'Загрузка...';
  @override
  String get uploadPinButton => 'Загрузить пин';
  @override
  String get selectMediaPrompt =>
      'Пожалуйста, сначала выберите фото или видео.';
  @override
  String get videoNotReady => 'Видеофайл не готов.';
  @override
  String get enterTitlePrompt => 'Пожалуйста, укажите название для этого пина';
  @override
  String get pinUploadedSuccess => 'Пин загружен';
  @override
  String get videoUploadedSuccess => 'Видео загружено';
  @override
  String get uploadFailed => 'Не удалось загрузить пин.';
  @override
  String get videoFileTooLarge => 'Размер видео превышает 30 МБ';
  @override
  String get compressingVideo => 'Сжатие видео (720p H.264)...';
  @override
  String get optimizingVideoSize => 'Оптимизация размера видео...';
  @override
  String get addCatchyTitle => 'Добавьте привлекательное название';
  @override
  String get descriptionOptional => 'Описание (необязательно)';
  @override
  String get whatIsPinAboutNotes =>
      'О чем этот пин? Добавьте подробности или заметки...';

  // Profile & Appearance
  @override
  String get profileAndSettings => 'Профиль и настройки';
  @override
  String get displayName => 'Отображаемое имя';
  @override
  String get username => 'Имя пользователя';
  @override
  String get themeSettings => 'Настройки темы';
  @override
  String get mode => 'Режим';
  @override
  String get themeSystem => 'Системная';
  @override
  String get themeDark => 'Темная';
  @override
  String get themeLight => 'Светлая';
  @override
  String get customPalette => 'Своя палитра';
  @override
  String get enableGradient => 'Фонтанная заливка';
  @override
  String get patternBackground => 'Фоновый узор';
  @override
  String get pins => 'Пины';
  @override
  String get languageAndText => 'Язык и текст';
  @override
  String get language => 'Язык';
  @override
  String get selectLanguage => 'Выберите язык';
  @override
  String get autoTagging => 'Автоматические теги';
  @override
  String get showLikeCounts => 'Количество лайков';
  @override
  String get experimental => 'Экспериментально';
  @override
  String get colorPalettes => 'Цветовые палитры';
  @override
  String get editColors => 'Настроить цвета';
  @override
  String get security => 'Безопасность';
  @override
  String get changePassword => 'Сменить пароль';
  @override
  String get oldPassword => 'Текущий пароль';
  @override
  String get newPassword => 'Новый пароль';
  @override
  String get confirmNewPassword => 'Подтвердите новый пароль';
  @override
  String get passwordChangedSuccess => 'Пароль изменен';
  @override
  String get passwordsDoNotMatch => 'Пароли не совпадают';
  @override
  String get passwordTooShort => 'Пароль должен быть не менее 8 символов';
  @override
  String get currentPasswordRequired => 'Пожалуйста, введите текущий пароль';
  @override
  String get applyPalette => 'Применить палитру';
  @override
  String get preview => 'Предпросмотр';
  @override
  String get startColorTopLeft => 'Начальный цвет (верх-лево)';
  @override
  String get endColorBottomRight => 'Конечный цвет (низ-право)';
  @override
  String get signOut => 'Выйти';
  @override
  String get signOutConfirmMessage =>
      'Вы уверены, что хотите выйти из учетной записи Pinberry?';
  @override
  String get saveProfileDetails => 'Сохранить данные профиля';
  @override
  String get profileSaved => 'Профиль обновлен';
  @override
  String get profilePictureUpdated => 'Аватар профиля обновлен';
  @override
  String get failedToUpdateProfile => 'Не удалось обновить профиль.';

  // Server Configuration & Details
  @override
  String get advanced => 'Дополнительно';
  @override
  String get serverConfiguration => 'Настройка сервера';
  @override
  String get serverUrl => 'Адрес сервера';
  @override
  String get serverUrlHint => 'https://pinberry.example.com';
  @override
  String get localLanUrlOptional => 'Локальный адрес (необязательно)';
  @override
  String get localLanUrlHint => 'http://192.168.1.50:8090';
  @override
  String get localLanUrlHelper =>
      'Используется дома по Wi-Fi для прямой передачи';
  @override
  String get invalidServerUrl => 'Введите корректный адрес http:// или https://';
  @override
  String get testConnection => 'Проверить соединение';
  @override
  String get testingConnection => 'Проверка...';
  @override
  String get connectedStatus => 'Подключено';
  @override
  String get unreachableStatus => 'Недоступен';
  @override
  String get serverNotConfigured => 'Укажите адрес сервера для входа';
  @override
  String get serverSaved => 'Сервер обновлен';
  @override
  String get serverDetails => 'Сведения о сервере';
  @override
  String get serviceProvider => 'Провайдер';
  @override
  String get webLink => 'Веб-адрес';
  @override
  String get activeConnection => 'Подключение';
  @override
  String get ipAddress => 'IP-адрес';
  @override
  String get status => 'Статус';
  @override
  String get capabilities => 'Возможности';
  @override
  String get webSharePreviews => 'Веб-превью ссылок';
  @override
  String get edgeVideoCache => 'Кэширование видео';
  @override
  String get aiAutoTagging => 'ИИ авто-теги';
  @override
  String get available => 'Доступно';
  @override
  String get unavailable => 'Недоступно';
  @override
  String get requiresCloudflareWorker => 'Требуется Cloudflare Worker';
  @override
  String get changeServer => 'Сменить сервер';
  @override
  String get changeServerConfirmTitle => 'Сменить сервер';
  @override
  String get changeServerConfirmMessage =>
      'Вы выйдете из аккаунта, а кэш медиа будет очищен для подключения к другому серверу.';
  @override
  String get directLan => 'Локальная сеть';
  @override
  String get remoteHttps => 'Удаленный HTTPS';
  @override
  String get notConfigured => 'Не указан';
  @override
  String get copiedToClipboard => 'Скопировано';
  @override
  String get albumShareRequiresWorker =>
      'Ссылки на коллекции требуют Cloudflare Worker';
  @override
  String get failedToShareFile => 'Не удалось подготовить файл для отправки';
  @override
  String get addMedia => 'Добавить медиа';
  @override
  String get openGallery => 'Открыть галерею';
  @override
  String get camera => 'Камера';
  @override
  String get video => 'Видео';
  @override
  String get crop => 'Обрезать';
  @override
  String get regenerateTags => 'Обновить теги';
  @override
  String get copyRecent => 'Недавние';
  @override
  String get photoFileTooLarge => 'Фото превышает лимит 21 МБ';
  @override
  String get discardDraftTitle => 'Удалить черновик?';
  @override
  String get discardDraftMessage =>
      'Выбранные файлы и изменения будут сброшены.';
  @override
  String get discard => 'Удалить';

  // Dynamic Formatter Functions
  @override
  String createPinsCount(int count) =>
      'Создать ${_pluralRu(count, 'пин', 'пина', 'пинов')}';
  @override
  String postCount(int count) => 'Опубликовать ($count)';
  @override
  String uploadPinsCount(int count) =>
      'Загрузить ${_pluralRu(count, 'пин', 'пина', 'пинов')}';
  @override
  String uploadingProgress(int current, int total) =>
      'Загрузка $current из $total';
  @override
  String pinsUploadedSuccess(int count) =>
      'Загружено ${_pluralRu(count, 'пин', 'пина', 'пинов')}';
  @override
  String photoMissingTitle(int index) => 'У фото #$index нет названия';
  @override
  String batchLimitReached(int max) => 'Максимум $max файлов за раз';
  @override
  String partialUploadSummary(int uploaded, int total, int failedIndex) =>
      'Загружено $uploaded из $total. Файл #$failedIndex не загрузился — нажмите Опубликовать для повтора.';
  @override
  String discardDraftCountTitle(int count) =>
      'Удалить $count несохранённых пинов?';
  @override
  String pinsCount(int count) => _pluralRu(count, 'пин', 'пина', 'пинов');
  @override
  String addPinsCount(int count) =>
      'Добавить ${_pluralRu(count, 'пин', 'пина', 'пинов')}';
  @override
  String addCount(int count) => 'Добавить ($count)';
  @override
  String selectedPinsCount(int count) => '$count выбрано';
  @override
  String uploadedAt(String date) => 'Загружено $date';
  @override
  String commentsCount(int count) =>
      _pluralRu(count, 'комментарий', 'комментария', 'комментариев');
  @override
  String searchChipLabel(String query) => 'Поиск: "$query"';
  @override
  String removePinsFromAlbumConfirm(int count, String albumTitle) =>
      'Убрать ${_pluralRu(count, 'пин', 'пина', 'пинов')} из альбома "$albumTitle"? Они останутся в вашей ленте.';
  @override
  String deleteAlbumConfirmNamed(String albumTitle) =>
      'Вы уверены, что хотите удалить "$albumTitle"? Пины из него останутся в вашей ленте.';
  @override
  String copiedTagsFromLatestPin(int count) =>
      'Скопировано ${_pluralRu(count, 'тег', 'тега', 'тегов')} из последнего пина';
  @override
  String compressionPercentCompleted(int percent) => '$percent% выполнено';
  @override
  String videoDurationLimitExceeded(String durationSec) =>
      'Длительность видео не должна превышать 30 сек';
  @override
  String saveFailedWithReason(String reason) => 'Не удалось сохранить: $reason';
  @override
  String pickPhotoFailed(String error) => 'Не удалось выбрать фото: $error';
  @override
  String processVideoFailed(String error) =>
      'Не удалось обработать видео: $error';
  @override
  String pickAvatarFailed(String error) => 'Не удалось выбрать аватар: $error';
  @override
  String errorPlayingVideo(String error) =>
      'Ошибка воспроизведения видео: $error';
  @override
  String downloadingVideoPercent(int percent) =>
      'Загрузка видео ($percent%)...';
  @override
  String cachingToDiskPercent(int percent) => 'Кэширование на диск ($percent%)';
  @override
  String bufferingPercent(int percent) => 'Буферизация ($percent%)';
  @override
  String loadingVideoSeconds(int seconds) => 'Загрузка видео ($seconds сек)...';
}
