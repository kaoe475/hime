import '../notifications/reminder_scheduler.dart';

/// Простые строки интерфейса ru/en без codegen.
/// Когда строк станет много — переедем на ARB + gen-l10n.
class AppStrings {
  const AppStrings(this.languageCode);

  final String languageCode;

  bool get isRu => languageCode == 'ru';

  String _t(String ru, String en) => isRu ? ru : en;

  String get appName => 'HiMe';

  String get tabChats => _t('Чаты', 'Chats');
  String get tabData => _t('Данные', 'Data');
  String get tabSettings => _t('Настройки', 'Settings');

  String get chatsTitle => _t('Чаты', 'Chats');
  String get chatsEmptyTitle => _t('Пока нет чатов', 'No chats yet');
  String get chatsEmptyBody => _t(
    'Создайте первый чат: расписание, повторение или разбор.',
    'Create your first chat: schedule, repetition, or triage.',
  );
  String get createChat => _t('Создать чат', 'Create chat');
  String get newChat => _t('Новый чат', 'New chat');
  String stepOf(int step, int total) =>
      _t('Шаг $step из $total', 'Step $step of $total');
  String get next => _t('Далее', 'Next');
  String get back => _t('Назад', 'Back');
  String get create => _t('Создать', 'Create');
  String get cancel => _t('Отмена', 'Cancel');
  String get save => _t('Сохранить', 'Save');
  String get delete => _t('Удалить', 'Delete');
  String get search => _t('Поиск', 'Search');
  String get searchSoon => _t('Поиск появится позже', 'Search is coming later');

  String get fieldName => _t('Название', 'Name');
  String get fieldNameHint =>
      _t('Например, «Английский»', 'For example, "English"');
  String get fieldDescription => _t('Описание', 'Description');
  String get fieldDescriptionHint =>
      _t('Зачем этот чат', 'What is this chat for');
  String get addAvatar => _t('Добавить аватарку', 'Add avatar');
  String get changeAvatar => _t('Изменить аватарку', 'Change avatar');
  String get removeAvatar => _t('Убрать аватарку', 'Remove avatar');

  String get chooseMode => _t('Режим чата', 'Chat mode');
  String get chooseModeHint => _t(
    'Выберите один режим — он определяет, как живёт чат.',
    'Pick one mode — it defines how the chat lives.',
  );

  String get modeSchedule => _t('Расписание', 'Schedule');
  String get modeRepetition => _t('Повторение', 'Repetition');
  String get modeTriage => _t('Разбор', 'Triage');
  String get modePlugin => _t('Чаты плагинов', 'Plugin chats');

  String get modeScheduleDesc => _t(
    'Напоминает о действиях по дням и времени.',
    'Reminds you about actions by days and time.',
  );
  String get modeRepetitionDesc => _t(
    'Возвращает материалы вопросами и тестами.',
    'Brings materials back as questions and tests.',
  );
  String get modeTriageDesc => _t(
    'Помогает разобрать ссылки, файлы и заметки.',
    'Helps process links, files, and notes.',
  );
  String get modePluginDesc => _t(
    'Подключает внешний сервис, например GitHub.',
    'Connects an external service, for example GitHub.',
  );

  String get depNone => _t('Без зависимостей', 'No dependencies');
  String get depAi => _t('Нужна нейронка', 'AI required');
  String get depAiOptional => _t('Желательна нейронка', 'AI recommended');
  String get depData => _t('Нужны материалы', 'Materials needed');
  String get depPlugin => _t('Нужен плагин', 'Plugin needed');

  String get setupScheduleTitle => _t('Первое напоминание', 'First reminder');
  String get setupScheduleHint => _t(
    'Можно пропустить и добавить позже.',
    'You can skip it and add later.',
  );
  String get reminderAction => _t('Действие', 'Action');
  String get reminderActionHint =>
      _t('Например, «Читать 20 страниц»', 'For example, "Read 20 pages"');
  String get reminderTime => _t('Время', 'Time');
  String get reminderTimeHint => '20:00';
  String get weekdays => _t('Дни недели', 'Weekdays');
  String get invalidTime =>
      _t('Введите время в формате ЧЧ:ММ', 'Enter time as HH:MM');
  String get modeSettingsSoon => _t(
    'Настройки этого режима появятся на следующем этапе. Чат уже создан.',
    "This mode's settings will come in the next step. The chat already exists.",
  );

  String get chatWelcomeSchedule => _t(
    'Чат создан. Добавьте напоминание — и я напишу в нужное время.',
    'Chat created. Add a reminder — I will write at the right time.',
  );
  String get chatWelcomeRepetition => _t(
    'Чат создан. Добавьте материалы, чтобы начать повторять.',
    'Chat created. Add materials to start repeating.',
  );
  String get chatWelcomeTriage => _t(
    'Чат создан. Пришлите ссылку или текст — я помогу разобрать.',
    'Chat created. Send a link or text — I will help triage it.',
  );
  String get chatWelcomePlugin => _t(
    'Чат создан. Плагины появятся позже.',
    'Chat created. Plugins are coming later.',
  );

  String get noMessages => _t('Сообщений пока нет', 'No messages yet');
  String get messageHint => _t('Сообщение…', 'Message…');
  String get send => _t('Отправить', 'Send');
  String get noMessagesShort => _t('Нет сообщений', 'No messages');

  String get reminders => _t('Напоминания', 'Reminders');
  String get addReminder => _t('Добавить напоминание', 'Add reminder');
  String get scheduleEmpty => _t('Нет напоминаний', 'No reminders');
  String get scheduleEmptyBody => _t(
    'Добавьте действие, время и дни недели.',
    'Add an action, time, and weekdays.',
  );

  String get dataTitle => _t('Данные', 'Data');
  String get dataEmptyTitle => _t('Здесь пока пусто', 'Nothing here yet');
  String get dataEmptyBody => _t(
    'Файлы, ссылки, заметки, списки и словари будут храниться тут.',
    'Files, links, notes, lists, and dictionaries will live here.',
  );
  String get addData => _t('Добавить', 'Add');
  String get dataType => _t('Тип', 'Type');
  String get typeNote => _t('Заметка', 'Note');
  String get typeLink => _t('Ссылка', 'Link');
  String get typeFile => _t('Файл', 'File');
  String get typeCard => _t('Карточка', 'Card');
  String get typeList => _t('Список', 'List');
  String get typeDictionary => _t('Словарь', 'Dictionary');
  String get typeTable => _t('Таблица', 'Table');
  String get typeCode => _t('Код', 'Code');
  String get dataTitleField => _t('Заголовок', 'Title');
  String get dataUrl => _t('Ссылка', 'URL');
  String get dataTags => _t('Теги', 'Tags');
  String get dataTagsHint =>
      _t('через запятую: учёба, книги', 'comma-separated: study, books');
  String get dataImport => _t('Импортировать', 'Import');
  String get importFile => _t('Файл', 'File');
  String get importFileBody => _t(
    'CSV, TSV, TXT или Markdown-заметка',
    'CSV, TSV, TXT, or a Markdown note',
  );
  String get importAnki => _t('Anki (.apkg)', 'Anki (.apkg)');
  String get importAnkiBody => _t(
    'Коллекция Anki: карточки «вопрос — ответ»',
    'Anki collection: question — answer cards',
  );
  String get importPaste => _t('Вставить текст', 'Paste text');
  String get importPasteBody => _t(
    'Список, словарь, карточки или заметка',
    'List, dictionary, cards, or note',
  );
  String get importTextHint => _t('Вставьте текст…', 'Paste text…');
  String get importEmptyText => _t('Введите текст', 'Enter text');
  String get importError => _t(
    'Не удалось импортировать: проверьте формат и содержимое',
    'Could not import: check the format and contents',
  );
  String importDone(int entries, int skipped) => skipped > 0
      ? _t(
          'Импортировано: $entries, пропущено: $skipped',
          'Imported: $entries, skipped: $skipped',
        )
      : _t('Импортировано: $entries', 'Imported: $entries');
  String get dataFilterAll => _t('Все', 'All');
  String get dataCardLabel => _t('Из Данных', 'From Data');
  String get attachData => _t('Прикрепить из Данных', 'Attach from Data');
  String get attachDataEmpty =>
      _t('В «Данных» пока нет объектов', 'No Data items yet');
  String get attachDataNoMatch => _t('Ничего не найдено', 'Nothing found');
  String get unlinkFromChat => _t('Открепить от чата', 'Detach from chat');
  String get cardMissing =>
      _t('Объект удалён из «Данных»', 'Item was deleted from Data');
  String get dataContent => _t('Содержимое', 'Content');
  String get dataDescription => _t('Описание', 'Description');
  String get dataDescriptionHint =>
      _t('Кратко, о чём объект', 'A short note about the item');
  String get dataEditTitle => _t('Объект', 'Item');
  String get dataFilePick => _t('Выбрать файл', 'Pick a file');
  String get dataFileReplace => _t('Заменить файл', 'Replace file');
  String get dataFileRemove => _t('Убрать файл', 'Remove file');
  String get dataFileMissing =>
      _t('Файл не выбран или недоступен', 'No file or file is unavailable');
  String get dataFileSoon =>
      _t('Импорт файлов появится позже', 'File import is coming later');
  String get dataSaved => _t('Сохранено', 'Saved');
  String get dataSaveError => _t('Не удалось сохранить', 'Could not save');
  String get deleteDataTitle => _t('Удалить объект?', 'Delete item?');
  String get deleteDataBody =>
      _t('Объект исчезнет из «Данных».', 'The item will disappear from Data.');
  String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes ${_t('Б', 'B')}';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} ${_t('КБ', 'KB')}';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(1)} ${_t('МБ', 'MB')}';
    return '${(mb / 1024).toStringAsFixed(1)} ${_t('ГБ', 'GB')}';
  }

  String get settingsTitle => _t('Настройки', 'Settings');
  String get settingsAppearance => _t('Внешний вид', 'Appearance');
  String get settingsTheme => _t('Тема', 'Theme');
  String get themeSystem => _t('Как в системе', 'Follow system');
  String get themeLight => _t('Светлая', 'Light');
  String get themeDark => _t('Тёмная', 'Dark');
  String get settingsAi => _t('Нейронки', 'AI');
  String get settingsAiKey => _t('API-ключ', 'API key');
  String get settingsAiSoon => _t(
    'Подключение провайдеров появится на следующем этапе. Ключи будут храниться в защищённом хранилище.',
    'Provider setup is coming in the next step. Keys will live in secure storage.',
  );
  String get settingsData => _t('Данные и резервные копии', 'Data and backups');
  String get settingsExport => _t('Экспортировать архив', 'Export archive');
  String get settingsExportBody => _t(
    'Zip с чатами, данными, вложениями и настройками.',
    'Zip with chats, data, attachments, and settings.',
  );
  String get settingsImport => _t('Импортировать архив', 'Import archive');
  String get settingsImportBody => _t(
    'Полностью заменит текущие данные содержимым архива.',
    'Replaces all current data with the archive contents.',
  );
  String get settingsExportSoon => _t('Скоро', 'Soon');
  String get archiveExported => _t('Архив сохранён', 'Archive saved');
  String get archiveExportError =>
      _t('Не удалось сохранить архив', 'Could not save the archive');
  String get archiveImportTitle =>
      _t('Заменить все данные?', 'Replace all data?');
  String get archiveImportBody => _t(
    'Чаты, сообщения, напоминания, объекты «Данных» и настройки будут заменены содержимым архива. Отменить это нельзя.',
    'Chats, messages, reminders, Data items, and settings will be replaced by the archive contents. This cannot be undone.',
  );
  String get archiveConfirm => _t('Заменить', 'Replace');
  String get archiveImported => _t('Архив восстановлен', 'Archive restored');
  String get archiveImportError => _t(
    'Не удалось восстановить архив: файл повреждён или не подходит',
    'Could not restore the archive: the file is damaged or unsupported',
  );
  String get settingsAbout => _t('О приложении', 'About');
  String settingsVersion(String version) =>
      _t('Версия $version', 'Version $version');
  String get settingsExactAlarms => _t('Точные напоминания', 'Exact reminders');
  String get settingsExactAlarmsBody => _t(
    'Разрешите точные будильники, иначе напоминания могут опаздывать.',
    'Allow exact alarms, otherwise reminders may be late.',
  );
  String get settingsExactAlarmsAction =>
      _t('Открыть настройки', 'Open settings');
  String get aboutBody => _t(
    'HiMe — локальный блокнот для саморазвития. Все данные хранятся на устройстве.',
    'HiMe is a local notebook for self-development. All data stays on your device.',
  );

  String get deleteChatTitle => _t('Удалить чат?', 'Delete chat?');
  String get deleteChatBody => _t(
    'Сообщения и напоминания удалятся. Объекты в «Данных» останутся.',
    'Messages and reminders will be deleted. Data items will stay.',
  );
  String get chatDeleted => _t('Чат удалён', 'Chat deleted');

  String notificationTitle(String action) =>
      _t('Пора: $action', 'Time for: $action');
  String get notificationBody => _t(
    'Откройте чат, чтобы отметить выполнение',
    'Open the chat to mark it done',
  );

  NotificationActionLabels get notificationActions => NotificationActionLabels(
    done: reminderActionDone,
    snooze: reminderActionSnooze,
    skip: reminderActionSkip,
  );

  String get reminderActionDone => _t('Сделано', 'Done');
  String get reminderActionSnooze => _t('+15 мин', '+15 min');
  String get reminderActionSkip => _t('Пропустить', 'Skip');
  String get reminderStatusDone => _t('Сделано', 'Done');
  String get reminderStatusSnooze => _t('Перенесено', 'Snoozed');
  String get reminderStatusSkip => _t('Пропущено', 'Skipped');
  String reminderDoneAt(String time) =>
      _t('✅ Отмечено в $time', '✅ Done at $time');
  String reminderSnoozedTo(String time) =>
      _t('Перенесено: напомню в $time', 'Snoozed: will remind at $time');
  String reminderSkipped(String action) =>
      _t('Пропущено: $action', 'Skipped: $action');

  String get repeatByWeekdays => _t('По дням недели', 'By weekday');
  String get repeatOneOff => _t('Разово', 'One-off');
  String get reminderDate => _t('Дата', 'Date');
  String get pickDate => _t('Выбрать дату', 'Pick a date');
  String formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.${date.year}';

  String get today => _t('Сегодня', 'Today');
  String get yesterday => _t('Вчера', 'Yesterday');

  String weekdayShort(int weekday) {
    const ru = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final list = isRu ? ru : en;
    return list[(weekday - 1).clamp(0, 6)];
  }

  String get avatarHint => _t(
    'Аватарка необязательна. Если передумаете — уберём.',
    'The avatar is optional. You can remove it later.',
  );
  String get avatarPick => _t('Выбрать из галереи', 'Pick from gallery');
  String get nameRequired => _t('Введите название', 'Enter a name');
  String get nameTooLong => _t('Не больше 60 символов', 'Up to 60 characters');
  String get noWeekdays =>
      _t('Выберите хотя бы один день', 'Pick at least one day');
  String get everyDay => _t('Каждый день', 'Every day');
  String get weekdaysShort => _t('Будни', 'Weekdays');
  String get weekends => _t('Выходные', 'Weekends');
  String get pluginUnavailable => _t(
    'Плагин ещё не установлен — режим станет доступен позже.',
    'No plugin installed yet — this mode will unlock later.',
  );
  String get setupRepetitionHint => _t(
    'Материалы хранятся в «Данных» как объект-контейнер, а чат ссылается на них.',
    'Materials live in Data as a container item, and the chat references them.',
  );
  String get setupRepetitionTitle =>
      _t('Контейнер повторения', 'Repetition container');
  String get setupRepetitionMaterials => _t('Карточки', 'Cards');
  String get setupRepetitionMaterialsHint => _t(
    'Необязательно сейчас. Каждая строка: вопрос — ответ',
    'Optional now. One card per line: question — answer',
  );
  String get setupRepetitionScheduling =>
      _t('Расписание повторений', 'Review scheduling');
  String get setupRepetitionSrs => _t('Алгоритм SRS', 'SRS algorithm');
  String get setupRepetitionManual => _t('Ручной интервал', 'Manual interval');

  String get repetitionNoContainer => _t(
    'К чату пока не привязан контейнер повторения.',
    'No repetition container is attached to this chat yet.',
  );
  String get repetitionCreateContainer =>
      _t('Создать контейнер', 'Create container');
  String get repetitionPickExisting =>
      _t('Взять из «Данных»', 'Pick from Data');
  String get repetitionPickEmpty =>
      _t('В «Данных» нет объектов-карточек', 'No card items in Data yet');
  String get repetitionStart => _t('Повторить', 'Review');
  String get repetitionNoCards =>
      _t('В контейнере пока нет карточек', 'No cards in the container yet');
  String get repetitionNothingDue =>
      _t('На сегодня всё повторено', 'Nothing due today');
  String get repetitionSettings =>
      _t('Настройки повторения', 'Repetition settings');
  String get repetitionScheduling => _t('Расписание', 'Scheduling');
  String get repetitionSrs => _t('Алгоритм SRS', 'SRS algorithm');
  String get repetitionManual => _t('Ручной интервал', 'Manual interval');
  String get repetitionManualDays => _t('Интервал, дней', 'Interval, days');
  String get repetitionDailyLimit => _t('Карточек в день', 'Cards per day');
  String get repetitionInvalidDays =>
      _t('Введите целое число от 1 до 3650', 'Enter an integer from 1 to 3650');
  String get repetitionInvalidLimit =>
      _t('Введите целое число от 1 до 500', 'Enter an integer from 1 to 500');
  String get repetitionSettingsSaved =>
      _t('Настройки сохранены', 'Settings saved');
  String get repetitionReset => _t('Сбросить прогресс', 'Reset progress');
  String get repetitionResetTitle =>
      _t('Сбросить прогресс?', 'Reset progress?');
  String get repetitionResetBody => _t(
    'Все карточки снова станут новыми.',
    'All cards will become new again.',
  );
  String get repetitionResetDone => _t('Прогресс сброшен', 'Progress reset');
  String repetitionStats(int total, int due, int learned) => _t(
    'Всего $total · к повторению $due · выучено $learned',
    'Total $total · due $due · learned $learned',
  );
  String repetitionEveryDays(int days) =>
      _t('каждые $days дн.', 'every $days d');
  String repetitionLimitShort(int limit) =>
      _t('лимит $limit в день', '$limit/day');
  String get repetitionAddCards => _t('Добавить карточки', 'Add cards');
  String get repetitionAddCardsHint => _t(
    'Каждая строка: вопрос — ответ',
    'One card per line: question — answer',
  );
  String get repetitionAddCardsExample =>
      _t('hello — привет\ncat — кот', 'hello — привет\ncat — кот');
  String get repetitionImportAnki =>
      _t('Импортировать Anki (.apkg)', 'Import Anki (.apkg)');
  String repetitionCardsAdded(int count) =>
      _t('Добавлено карточек: $count', 'Cards added: $count');
  String get repetitionCardsNothingAdded =>
      _t('Новых карточек нет', 'No new cards');
  String get repetitionBadText => _t(
    'Не удалось разобрать строки. Формат: вопрос — ответ',
    'Could not parse lines. Format: question — answer',
  );
  String get repetitionShowAnswer => _t('Показать ответ', 'Show answer');
  String get repetitionReviewAgain => _t('Снова', 'Again');
  String get repetitionReviewHard => _t('Трудно', 'Hard');
  String get repetitionReviewGood => _t('Хорошо', 'Good');
  String get repetitionReviewEasy => _t('Легко', 'Easy');
  String get repetitionReviewed => _t('Повторил', 'Reviewed');
  String repetitionProgressOf(int current, int total) =>
      _t('$current из $total', '$current of $total');
  String repetitionSessionDone(int reviewed) => _t(
    'Готово! Повторено карточек: $reviewed',
    'Done! Cards reviewed: $reviewed',
  );
  String get repetitionClose => _t('Закрыть', 'Close');
  String get setupTriageHint => _t(
    'Разбор работает и без нейронки: можно складывать ссылки и заметки, а ИИ подключим позже.',
    'Triage works without AI: collect links and notes now, connect AI later.',
  );
  String get setupPluginHint => _t(
    'Чаты плагинов появятся после установки первого плагина.',
    'Plugin chats arrive after the first plugin is installed.',
  );
  String get skip => _t('Пропустить', 'Skip');
  String get createError =>
      _t('Не удалось создать чат', 'Could not create the chat');
  String get exitTitle => _t('Выйти без сохранения?', 'Leave without saving?');
  String get exitBody =>
      _t('Введённые данные не сохранятся.', 'Your input will not be saved.');
  String get stay => _t('Остаться', 'Stay');
  String get leave => _t('Выйти', 'Leave');
  String get scheduleSkipped => _t(
    'Чат создан без напоминаний. Добавить можно в любой момент.',
    'Chat created without reminders. You can add one anytime.',
  );
  String get dataViewList => _t('Список', 'List');
  String get dataViewGrid => _t('Сетка', 'Grid');
  String get dataSearchHint => _t('Искать в данных', 'Search data');
  String get dataNothingFound => _t('Ничего не найдено', 'Nothing found');
  String get settingsLanguage => _t('Язык', 'Language');
  String get languageRu => 'Русский';
  String get languageEn => 'English';
  String get exactAlarmsUnavailable => _t(
    'Система не разрешила точные будильники. Напоминания будут приблизительными.',
    'Exact alarms were not allowed. Reminders will be approximate.',
  );
  String get exactAlarmsGranted =>
      _t('Точные напоминания разрешены.', 'Exact reminders are allowed.');
  String get notificationsDenied => _t(
    'Уведомления запрещены. Включите их в настройках Android.',
    'Notifications are blocked. Enable them in Android settings.',
  );
  String get selectAvatarTitle => _t('Аватарка', 'Avatar');
  String get selectAvatarGallery =>
      _t('Выбрать из галереи', 'Choose from gallery');
  String get retry => _t('Повторить', 'Retry');
  String get errorTitle => _t('Что-то пошло не так', 'Something went wrong');
}
